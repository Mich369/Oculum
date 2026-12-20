part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member, unused_element

const oculumInventoryCatalogCategoryLabels = <String, String>{
  'all': 'Tutte le categorie',
  'weapon': 'Armi',
  'armor': 'Armature e vesti',
  'shield': 'Scudi',
  'item': 'Oggetti',
  'consumable': 'Consumabili',
  'food': 'Cibo e bevande',
  'material': 'Materiali',
  'scroll': 'Scroll',
  'companion': 'Compagni ed evocazioni',
};

const oculumLunarSymbolIllustration =
    'assets/oculum/home_art_authored/lunar_symbol_vaitern_canon_20261117.webp';

List<InventoryItem> oculumLunarSymbolPieces() => [
  for (final piece in const [
    ('left', 'Mezzaluna sinistra', 'Left crescent'),
    ('center', 'Disco centrale', 'Central disc'),
    ('right', 'Mezzaluna destra', 'Right crescent'),
  ])
    InventoryItem(
      nome: 'Simbolo della Luna · ${piece.$2}',
      peso: .01,
      quantita: 1,
      note:
          '${piece.$2} in argento annerito, segnato da crateri. '
          'Pezzo del Simbolo della Luna · Vaitern · 60 Obser.',
      craftData: {
        'lunarSymbol': {
          'piece': piece.$1,
          'nameEn': piece.$3,
          'location': 'Vaitern',
          'obserPerPiece': 60,
        },
      },
    ),
];

bool oculumIsLunarSymbolPiece(InventoryItem item) {
  final symbol = item.craftData['lunarSymbol'];
  return symbol is Map &&
      const {'left', 'center', 'right'}.contains(symbol['piece']);
}

class _LunarSymbolPainter extends CustomPainter {
  const _LunarSymbolPainter(this.piece, {required this.lit});

  final String piece;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / 170, size.height / 120);
    canvas.save();
    canvas.translate(
      (size.width - 170 * scale) / 2,
      (size.height - 120 * scale) / 2,
    );
    canvas.scale(scale);
    final center = Offset(switch (piece) {
      'left' => 65,
      'right' => 105,
      _ => 85,
    }, 60);
    final disk = Path()..addOval(Rect.fromCircle(center: center, radius: 25));
    final face = piece == 'center'
        ? disk
        : Path.combine(
            PathOperation.difference,
            disk,
            Path()..addOval(
              Rect.fromCircle(
                center: center.translate(piece == 'left' ? 11 : -11, 0),
                radius: 24,
              ),
            ),
          );
    final bounds = face.getBounds();
    final colors = lit
        ? const [
            Color(0xff342475),
            Color(0xffdf87bb),
            Color(0xff9cdbf7),
            Color(0xff497edc),
            Color(0xff9158d4),
          ]
        : const [Color(0xff948f9a), Color(0xff3c3846), Color(0xff171621)];
    if (lit) {
      canvas.drawPath(
        face,
        Paint()
          ..color = const Color(0xaa9370e7)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawPath(
      face,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(bounds),
    );
    canvas.save();
    canvas.clipPath(face);
    for (final crater in const [
      (-15.0, -9.0, 4.0),
      (-16.0, 9.0, 3.5),
      (-6.0, -17.0, 3.0),
      (8.0, -4.0, 5.5),
      (13.0, 12.0, 4.0),
      (-5.0, 15.0, 3.0),
    ]) {
      final offset = center.translate(crater.$1, crater.$2);
      canvas.drawCircle(
        offset,
        crater.$3,
        Paint()..color = const Color(0x88403953),
      );
      canvas.drawArc(
        Rect.fromCircle(center: offset, radius: crater.$3),
        .2,
        2.4,
        false,
        Paint()
          ..color = const Color(0x668f879b)
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.restore();
    canvas.drawPath(
      face,
      Paint()
        ..color = lit ? const Color(0xffccb9f8) : const Color(0xffaaa3b4)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LunarSymbolPainter oldDelegate) =>
      piece != oldDelegate.piece || lit != oldDelegate.lit;
}

int oculumInventoryCatalogGrade(InventoryItem item) {
  final scroll = item.craftData['scroll'];
  return max(
    max(item.gradoOggetto, item.gradoRichiesto),
    scroll is Map ? readIntValue(scroll['grade']) : 0,
  );
}

Set<String> oculumInventoryCatalogCategories(InventoryItem item) {
  final categories = <String>{};
  if (item.arma) categories.add('weapon');
  if (item.bonusScudo > 0 ||
      item.bonusScudoOculum > 0 ||
      item.nome.toLowerCase().contains('scudo')) {
    categories.add('shield');
  }
  if (item.protegge && !categories.contains('shield')) categories.add('armor');
  if (item.monsterLoot['food'] is Map) categories.add('food');
  if (item.monsterLoot['material'] == true ||
      item.craftData['material'] != null) {
    categories.add('material');
  }
  if (item.craftData['scroll'] is Map) {
    categories.addAll({'scroll', 'consumable'});
  }
  if (item.craftData['alchemyPet'] != null ||
      item.craftData['pawn'] == true ||
      item.craftData['summoningEmblem'] is Map ||
      item.craftData['creatureCore'] == true) {
    categories.addAll({'companion', 'consumable'});
  }
  if (item.craftData['rpgConsumable'] is Map ||
      item.craftData['powerScanner'] == true ||
      item.craftData['resurrectionStone'] == true ||
      item.statGemStat.isNotEmpty ||
      item.craftData['fateSign'] is Map ||
      item.craftData['chaosSign'] is Map ||
      item.craftData['smokingHerbs'] is Map) {
    categories.add('consumable');
  }
  if (categories.isEmpty) categories.add('item');
  return categories;
}

Set<String> oculumInventorySearchElements(InventoryItem item) {
  final direct = oculumNormalizeElementId(item.elementoDanno);
  final scroll = item.craftData['scroll'];
  final abilities = <CharacterSkill>[
    ?item.ability,
    ?item.titleAbility,
    ...item.titleExtraAbilities,
    ...item.materialAbilities,
  ];
  return {
    if (direct != 'fisico' || item.arma || item.bonusDanno > 0) direct,
    if (scroll is Map && scroll['element'] is String)
      oculumNormalizeElementId(scroll['element'] as String),
    for (final ability in abilities)
      for (final form in ability.forme)
        for (final effect in form.effettiStrutturati)
          if (effect.enabled) oculumNormalizeElementId(effect.elementType),
  }..removeAll(const {'sconosciuto', 'tutti', 'tuttiidanni'});
}

/// Disposable search metadata. It never mutates or serializes its source items.
class OculumInventorySearchIndex {
  OculumInventorySearchIndex(Iterable<InventoryItem> items)
    : _entries = [
        for (final item in items)
          (
            item: item,
            name: oculumNormalizeText(item.nome),
            text: oculumNormalizeText(
              '${item.nome} ${item.note} ${item.buff} ${item.elementoDanno} '
              '${oculumRhinoStoneguardSearchAliases(item.craftData['scroll'])}',
            ),
            grade: oculumInventoryCatalogGrade(item),
            categories: oculumInventoryCatalogCategories(item),
          ),
      ];

  final List<
    ({
      InventoryItem item,
      String name,
      String text,
      int grade,
      Set<String> categories,
    })
  >
  _entries;

  List<InventoryItem> search({
    String query = '',
    String category = 'all',
    int grade = -1,
    Set<String> preferredElements = const {},
  }) {
    final normalizedQuery = oculumNormalizeText(query);
    final eligible = _entries.where(
      (entry) =>
          (grade < 0 || entry.grade == grade) &&
          (category == 'all' ||
              (category == 'equipped' && entry.item.equipaggiata) ||
              entry.categories.contains(category)),
    );
    if (normalizedQuery.isEmpty) {
      return [for (final entry in eligible) entry.item];
    }
    final terms = normalizedQuery.split(' ');
    final nameQuery = OculumNameQuery(normalizedQuery);
    final prioritizeElement =
        nameQuery.hasRelatedNames && preferredElements.isNotEmpty;
    final ranked = <({InventoryItem item, int order, int score})>[];
    for (final (order, entry) in eligible.indexed) {
      final textMatch = terms.every(entry.text.contains);
      if (!textMatch && !nameQuery.hasRelatedNames) continue;
      final score = nameQuery.score(entry.name);
      if (!textMatch && score <= 0) continue;
      ranked.add((
        item: entry.item,
        order: order,
        score: nameQuery.rank(
          score,
          preferredElement:
              prioritizeElement &&
              score > 0 &&
              oculumInventorySearchElements(
                entry.item,
              ).any(preferredElements.contains),
        ),
      ));
    }
    ranked.sort((a, b) {
      final byRelevance = b.score.compareTo(a.score);
      return byRelevance != 0 ? byRelevance : a.order.compareTo(b.order);
    });
    return [for (final match in ranked) match.item];
  }
}

class _OculumInventoryWorkspace extends StatefulWidget {
  const _OculumInventoryWorkspace({super.key, required this.builder});
  final Widget Function(
    String query,
    String category,
    ValueChanged<String> changeQuery,
    ValueChanged<String> changeCategory,
    bool adding,
    VoidCallback toggleAdding,
  )
  builder;

  @override
  State<_OculumInventoryWorkspace> createState() =>
      _OculumInventoryWorkspaceState();
}

class _OculumInventoryWorkspaceState extends State<_OculumInventoryWorkspace> {
  Timer? _debounce;
  String _query = '';
  String _category = 'all';
  bool _adding = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    _query,
    _category,
    (value) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 180), () {
        if (mounted) setState(() => _query = value);
      });
    },
    (value) => setState(() => _category = value),
    _adding,
    () => setState(() => _adding = !_adding),
  );
}

class _OculumMasterCatalogBrowser extends StatefulWidget {
  const _OculumMasterCatalogBrowser({
    required this.owner,
    required this.loadItems,
  });
  final _OculumHomePageState owner;
  final List<InventoryItem> Function() loadItems;

  @override
  State<_OculumMasterCatalogBrowser> createState() =>
      _OculumMasterCatalogBrowserState();
}

class _OculumMasterCatalogBrowserState
    extends State<_OculumMasterCatalogBrowser> {
  late OculumInventorySearchIndex _index;
  late String _query;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _query = widget.owner.masterItemSearchController.text;
    _index = OculumInventorySearchIndex(widget.loadItems());
  }

  @override
  void didUpdateWidget(covariant _OculumMasterCatalogBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A parent rebuild can follow an item edit, recipe update or new online
    // sheet. Refresh then; typing and filtering rebuild only this local State.
    _index = OculumInventorySearchIndex(widget.loadItems());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.owner;
    final items = _index.search(
      query: _query,
      grade: owner.masterItemGradeFilter,
      category: owner.masterItemCategoryFilter,
      preferredElements: _query.trim().isEmpty
          ? const {}
          : owner.usableSheetSearchElements(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('master_catalog_search'),
          controller: owner.masterItemSearchController,
          onChanged: (value) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 180), () {
              if (mounted) setState(() => _query = value);
            });
          },
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: owner.t(
              'Cerca oggetti e homebrew',
              'Search items and homebrew',
            ),
          ),
        ),
        const SizedBox(height: 10),
        owner.inventoryFieldGrid([
          DropdownButtonFormField<int>(
            initialValue: owner.masterItemGradeFilter,
            isExpanded: true,
            decoration: InputDecoration(labelText: owner.t('Grado', 'Grade')),
            items: [
              DropdownMenuItem(
                value: -1,
                child: Text(owner.t('Tutti i gradi', 'All grades')),
              ),
              for (var grade = 0; grade <= 12; grade++)
                DropdownMenuItem(
                  value: grade,
                  child: Text(
                    'Grado ${grade == 0 ? '0' : owner.artLevelRoman(grade)}',
                  ),
                ),
            ],
            onChanged: (value) =>
                setState(() => owner.masterItemGradeFilter = value ?? -1),
          ),
          DropdownButtonFormField<String>(
            initialValue: owner.masterItemCategoryFilter,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: owner.t('Categoria', 'Category'),
            ),
            items: [
              for (final entry in oculumInventoryCatalogCategoryLabels.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) =>
                setState(() => owner.masterItemCategoryFilter = value ?? 'all'),
          ),
        ], minWidth: 220),
        const SizedBox(height: 10),
        if (owner.schedePersonaggio.isEmpty &&
            owner._masterOnlinePlayers().isEmpty)
          owner.smallInfoText(
            owner.t(
              'Nessun giocatore online nella campagna attiva.',
              'No players online in the active campaign.',
            ),
            color: Colors.orangeAccent,
          ),
        owner.smallInfoText(
          '${items.length} ${owner.t('oggetti nel catalogo', 'catalog items')}',
        ),
        if (items.isEmpty)
          owner.smallInfoText(
            owner.t('Nessun oggetto trovato.', 'No items found.'),
          )
        else
          SizedBox(
            height: min(480.0, max(180.0, items.length * 88.0)),
            child: ListView.builder(
              key: const ValueKey('master_catalog_results'),
              primary: false,
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Card(
                  color: const Color(0xFF11131A),
                  child: ListTile(
                    title: Text(
                      item.nome,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (item.note.isNotEmpty) item.note,
                        if (item.buff.isNotEmpty) item.buff,
                        if (item.arma) owner.t('Offensivo', 'Offensive'),
                        if (item.protegge) owner.t('Protettivo', 'Defensive'),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    trailing: IconButton(
                      tooltip: owner.t(
                        'Aggiungi a una scheda locale o online',
                        'Add to a local or online sheet',
                      ),
                      icon: Icon(
                        Icons.add_circle_outline,
                        color: owner.tertiaryColor,
                      ),
                      onPressed: () => owner._chooseCatalogDestination(item),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _StoryConstellationPainter extends CustomPainter {
  _StoryConstellationPainter(this.center, this.points);
  final Offset center;
  final List<Offset> points;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xffc3a46b)
      ..strokeWidth = 1;
    for (final point in points) {
      canvas.drawLine(center, point, paint);
    }
  }

  @override
  bool shouldRepaint(_StoryConstellationPainter old) =>
      old.center != center || !listEquals(old.points, points);
}

extension _OculumHomeTitlesInventoryPages on _OculumHomePageState {
  Future<Map<String, int>?> chooseGradeStatPoints(int points) async {
    const stats = <String, String>{
      'resilienza': 'Resilienza',
      'volonta': 'Volontà',
      'materia': 'Materia',
      'oculum': 'Oculum',
    };
    final values = {for (final key in stats.keys) key: 0};
    return showDialog<Map<String, int>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) {
          final assigned = values.values.fold<int>(0, (a, b) => a + b);
          return AlertDialog(
            backgroundColor: backgroundMidColor,
            title: Text(
              t('Distribuisci $points punti', 'Allocate $points points'),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in stats.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text(entry.value)),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: values[entry.key]! > 0
                              ? () => refresh(
                                  () => values[entry.key] =
                                      values[entry.key]! - 1,
                                )
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        SizedBox(
                          width: 32,
                          child: Text(
                            '${values[entry.key]}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: assigned < points
                              ? () => refresh(
                                  () => values[entry.key] =
                                      values[entry.key]! + 1,
                                )
                              : null,
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ),
                Text('$assigned / $points'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                onPressed: assigned == points
                    ? () => Navigator.pop(dialogContext, Map.of(values))
                    : null,
                child: Text(t('Conferma', 'Confirm')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget storyConstellationPanel() {
    final linked = diaryEntitiesFromLinks([
      for (final entry in journalEntries) entry.description,
      ...diarioPagine,
    ]).take(6).toList(growable: false);
    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Costellazione degli Occhi',
            style: TextStyle(
              color: tertiaryColor,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 190,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final center = Offset(constraints.maxWidth / 2, 90);
                final positions = List.generate(linked.length, (i) {
                  final angle = -pi / 2 + i * 2 * pi / max(1, linked.length);
                  return center +
                      Offset(
                        cos(angle) * min(140.0, constraints.maxWidth * .34),
                        sin(angle) * 66,
                      );
                });
                return InkWell(
                  key: const ValueKey('story_eye_constellation'),
                  onTap: () => openEyeMemory(),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _StoryConstellationPainter(
                            center,
                            positions,
                          ),
                        ),
                      ),
                      Positioned(
                        left: center.dx - 45,
                        top: center.dy - 34,
                        width: 90,
                        child: Column(
                          children: [
                            const OculumMemoryEye(role: 'party', size: 42),
                            Text(
                              nomeSchedaPersonaggio(schedaCorrente),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < linked.length; i++)
                        Positioned(
                          left: positions[i].dx - 45,
                          top: positions[i].dy - 24,
                          width: 90,
                          child: Column(
                            children: [
                              OculumMemoryEye(
                                role: diaryRoleLedger.eyeOf(linked[i]),
                                size: 30,
                              ),
                              Text(
                                linked[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (linked.isEmpty)
            const Text(
              'Gli Occhi si collegano quando scrivi nomi nei Diari, per esempio [[Luogo:Bosco Nero]].',
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _memoryHighlightsButton(),
              OutlinedButton.icon(
                onPressed: () => openEyeMemory(),
                icon: const Icon(Icons.hub),
                label: const Text('Apri la Costellazione degli Occhi'),
              ),
              if (_eyeManage)
                OutlinedButton.icon(
                  onPressed: () => openEyeMemory(campaign: true),
                  icon: const Icon(Icons.public),
                  label: const Text('Costellazione della campagna'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<DiaryEntity> diarySuggestionCatalogue() {
    final key =
        '$activeCampaignId:$schedaCorrente:$salvataggioMutazioneRevisione:${journalEntries.length}:${diarioPagine.length}:${monsterBookEntries.length}:${schedePersonaggio.length}';
    if (key == diarySuggestionCacheKey) return diarySuggestionCache;
    diarySuggestionCacheKey = key;
    return diarySuggestionCache = [
      ...diaryEntitiesFromLinks([
        for (final entry in journalEntries) entry.description,
        ...diarioPagine,
      ]),
      for (final monster in monsterBookEntries)
        DiaryEntity(
          'monster:${monster.id}',
          monster.nameIt,
          monster.isNpc ? 'npc' : 'creature',
          [monster.nameEn],
        ),
      for (var i = 0; i < schedePersonaggio.length; i++)
        DiaryEntity('character:$i', nomeSchedaPersonaggio(i), 'character'),
      for (final item in inventario)
        if (item.nome.trim().isNotEmpty)
          DiaryEntity(
            'inventory:${diaryKey(item.nome)}',
            item.nome,
            item.arma
                ? 'weapon'
                : item.protegge
                ? 'armor'
                : 'item',
          ),
      for (final skill in skills)
        if (skill.nome.trim().isNotEmpty)
          DiaryEntity('skill:${diaryKey(skill.nome)}', skill.nome, 'skill'),
      for (final title in titoli)
        if (title.nome.trim().isNotEmpty)
          DiaryEntity('title:${diaryKey(title.nome)}', title.nome, 'title'),
      for (final recipe in [...recipes, ...personalRecipes])
        if (recipe.name.trim().isNotEmpty)
          DiaryEntity(
            'recipe:${recipe.id}',
            recipe.name,
            recipe.recipeKind == 'forge' ? 'forge' : 'crafting',
          ),
    ];
  }

  void awardDiaryLinkInspiration() {
    final rewards = memoryInspiration.observeDocuments([
      for (var i = 0; i < journalEntries.length; i++)
        DiaryDocument(
          id: '$schedaCorrente:$i',
          author: nomeSchedaPersonaggio(schedaCorrente),
          diary: journalEntries[i].diaryName,
          title: journalEntries[i].title,
          text: journalEntries[i].description,
          day: journalEntries[i].cycleDay,
        ),
    ], difficulty: normalizedCampaignDifficulty());
    if (rewards.isEmpty) return;
    final log = <String>[];
    for (final type in rewards) {
      grantInspirationWithCap(type, 1, log);
    }
    aggiungiLog('Occhi della Memoria: ${log.join(', ')}');
  }

  Map<String, dynamic>? eyeMemoryDeathAtSettlement(
    Map<String, dynamic> token, {
    required String fightInstanceId,
    required String settlementId,
  }) {
    final hit = token['eyeMemoryFinalHit'];
    if (hit is! Map || hit['fightInstanceId'] != fightInstanceId) return null;
    final victim = publicInitiativeSourceTag(token);
    final killer = '${hit['killerTag'] ?? ''}'.trim();
    final attack = '${hit['attackId'] ?? ''}'.trim();
    final name = oculumReferenceEncounterTokenName(token).trim();
    if (victim.isEmpty ||
        killer.isEmpty ||
        attack.isEmpty ||
        name.isEmpty ||
        oculumSameSheetIdentity(victim, killer) ||
        campaignHasForgottenCharacter(victim) ||
        campaignHasForgottenCharacter(killer)) {
      return null;
    }
    return {
      'id': jsonEncode([settlementId, victim, attack]),
      'killerTag': killer,
      'victimTag': victim,
      'victimName': name,
      'day': currentWorldCalendarDay,
    };
  }

  void recordEyeMemoryDeaths(Object? rows) {
    if (rows is! List) return;
    for (final row in rows.whereType<Map>()) {
      final id = '${row['id'] ?? ''}'.trim();
      final killer = '${row['killerTag'] ?? ''}'.trim();
      final victim = '${row['victimTag'] ?? ''}'.trim();
      final name = '${row['victimName'] ?? ''}'.trim();
      if (id.isEmpty ||
          killer.isEmpty ||
          victim.isEmpty ||
          name.isEmpty ||
          oculumSameSheetIdentity(victim, killer) ||
          campaignHasForgottenCharacter(victim)) {
        continue;
      }
      final index = localSheetIndexForOculumTag(killer);
      if (index < 0) continue;
      final sheet = schedePersonaggio[index];
      if (sheet['realtimeSharedSheet'] == true) continue;
      final records = (sheet['eyeMemoryDeaths'] as List? ?? const [])
          .whereType<Map>()
          .toList();
      if (records.any((record) => record['id'] == id)) continue;
      sheet['eyeMemoryDeaths'] = [
        ...records,
        {
          'id': id,
          'victimTag': victim,
          'victimName': name,
          'day': max(0, readIntValue(row['day'])),
        },
      ];
    }
  }

  void recordEyeMemoryEscapes(int index, String observer, Map reward) {
    final data = reward['eyeMemoryEscapes'];
    if (data is! Map ||
        data['opponents'] is! List ||
        observer.isEmpty ||
        campaignHasForgottenCharacter(observer)) {
      return;
    }
    final teams = data['teams'];
    if (teams is! Map || !teams.containsKey(observer)) return;
    final left =
        data['observers'] is List &&
        (data['observers'] as List).contains(observer);
    final sheet = schedePersonaggio[index];
    final old = sheet['eyeMemoryEscapes'];
    final rows = <dynamic>[if (old is List) ...old];
    final seen = rows.whereType<Map>().map((r) => r['id']).toSet();
    for (final entry in (data['opponents'] as List).whereType<Map>()) {
      final tag = '${entry['tag'] ?? ''}'.trim();
      final name = '${entry['name'] ?? ''}'.trim();
      final fled = entry['fled'] == true;
      if ((!fled && !left) ||
          entry['team'] == teams[observer] ||
          entry['team'] == 'neutral' ||
          tag.isEmpty ||
          name.isEmpty ||
          oculumSameSheetIdentity(tag, observer) ||
          campaignHasForgottenCharacter(tag)) {
        continue;
      }
      final id = jsonEncode([reward['id'], observer, tag]);
      if (!seen.add(id)) continue;
      rows.add({
        'id': id,
        'opponentTag': tag,
        'opponentName': name,
        'opponentFled': fled,
        'day': max(0, readIntValue(data['day'])),
      });
    }
    if (rows.length > (old is List ? old.length : 0)) {
      sheet['eyeMemoryEscapes'] = rows;
    }
  }

  Widget _memoryHighlightsButton() => OutlinedButton.icon(
    onPressed: () => openEyeMemory(highlights: true),
    icon: const Icon(Icons.bookmarks_outlined),
    label: Text(t('Occhi dei Ricordi', 'Eyes of Memory')),
  );

  void openEyeMemory({bool campaign = false, bool highlights = false}) {
    final wholeCampaign = (campaign || highlights) && _eyeManage;
    final recipientTag = sheetTagAt(schedaCorrente);
    final room = diaryKnowledgeRoom();
    final roleLedger = diaryRoleLedger;
    final documents = <DiaryDocument>[
      if (!highlights) ...diaryKnowledgeSync.documentsFor(room, recipientTag),
    ];
    final combatMemories = <DiaryCombatDeath>[];
    final escapes = <DiaryCombatEscape>[];
    final personalRecords =
        <({String owner, String tag, Map<String, dynamic> sheet})>[];
    final campaignId = activeCampaignId;
    final questCampaign = permissionCampaignId;
    // Reading the board must not initialise a chest or settle any rewards.
    final questRewards = partyChestCampaigns[questCampaign]?['questRewards'];
    final english = linguaInglese;
    final targets = highlights
        ? _eyeTargets(recipientTag, manage: wholeCampaign)
        : null;
    final count = targets?.length ??
        (wholeCampaign ? max(1, schedePersonaggio.length) : 1);
    for (int index = 0; index < count; index++) {
      final sheetIndex = targets?[index].index ??
          (wholeCampaign ? index : schedaCorrente);
      final current = sheetIndex == schedaCorrente;
      final sheet = sheetIndex >= 0 && sheetIndex < schedePersonaggio.length
          ? schedePersonaggio[sheetIndex]
          : <String, dynamic>{};
      final owner = nomeSchedaPersonaggio(sheetIndex);
      final tag = sheet['sheetTag'];
      if (tag is String && tag.trim().isNotEmpty && tag != '---') {
        personalRecords.add((owner: owner, tag: tag, sheet: sheet));
      }
      final escaped = sheet['eyeMemoryEscapes'];
      if (escaped is List) {
        for (final row in escaped.whereType<Map>()) {
          final tag = '${row['opponentTag'] ?? ''}';
          if (campaignHasForgottenCharacter(tag)) continue;
          escapes.add(
            DiaryCombatEscape(
              id: '${row['id'] ?? ''}',
              observer: owner,
              ownerTag: '${sheet['sheetTag'] ?? ''}',
              opponentTag: tag,
              opponentName: '${row['opponentName'] ?? ''}',
              opponentFled: row['opponentFled'] == true,
              day: readIntValue(row['day']),
            ),
          );
        }
      }
      final deaths = sheet['eyeMemoryDeaths'];
      for (final row in (deaths is List ? deaths : const []).whereType<Map>()) {
        final victim = '${row['victimTag'] ?? ''}';
        if (campaignHasForgottenCharacter(victim)) continue;
        combatMemories.add(
          DiaryCombatDeath(
            id: '${row['id'] ?? ''}',
            killerName: owner,
            ownerTag: '${sheet['sheetTag'] ?? ''}',
            victimTag: victim,
            victimName: '${row['victimName'] ?? ''}',
            day: readIntValue(row['day']),
          ),
        );
      }
      if (highlights) continue;
      final entries = current
          ? journalEntries
          : (sheet['journalEntries'] is List
                    ? sheet['journalEntries'] as List
                    : const [])
                .whereType<Map>()
                .map((e) => JournalEntry.fromJson(Map<String, dynamic>.from(e)))
                .toList();
      final legacy = (sheet['diarioPagine'] is List
          ? sheet['diarioPagine'] as List
          : const []);
      final texts = <JournalEntry>[...entries];
      if (!current) {
        final linked = entries.map((e) => e.legacyPageIndex).toSet();
        for (int j = 0; j < legacy.length; j++) {
          if (!linked.contains(j)) {
            texts.add(
              JournalEntry(
                title: 'Pagina Diario ${j + 1}',
                description: '${legacy[j]}',
                cycleDay: 0,
                phase: '',
                location: '',
              ),
            );
          }
        }
      }
      for (int j = 0; j < texts.length; j++) {
        final e = texts[j];
        documents.add(
          DiaryDocument(
            id: '$sheetIndex:$j',
            author: nomeSchedaPersonaggio(sheetIndex),
            diary: e.diaryName,
            title: e.title,
            text: e.description,
            day: e.cycleDay,
          ),
        );
      }
    }
    var routeClosed = false;
    final sourceSheetIndex = schedaCorrente;
    final service = realtimeService;
    bool current() =>
        mounted &&
        !routeClosed &&
        activeCampaignId == campaignId &&
        permissionCampaignId == questCampaign &&
        identical(realtimeService, service) &&
        diaryKnowledgeRoom() == room &&
        identical(diaryRoleLedger, roleLedger) &&
        schedaCorrente == sourceSheetIndex &&
        sheetTagAt(sourceSheetIndex) == recipientTag &&
        (!wholeCampaign || _eyeManage);

    void addReceipts(DiaryMemory memory) {
      memory.addCombatEscapes(escapes, english: english);
      memory.addCombatDeaths(combatMemories, english: english);
      for (final record in personalRecords) {
        final runtime = record.sheet['planarRuntime'];
        memory.addRebirthHistory(
          history: runtime is Map ? runtime['rebirthHistory'] : null,
          campaign: campaignId,
          ownerTag: record.tag,
          owner: record.owner,
          english: english,
        );
        memory.addStoryReceipts(
          sheet: record.sheet,
          questRewards: questRewards,
          englishElementName: oculumElementDisplayEn,
          campaign: campaignId,
          questCampaign: questCampaign,
          ownerTag: record.tag,
          owner: record.owner,
          english: english,
        );
      }
    }

    // Reading short notes never parses journals or awards inspiration.
    if (highlights) {
      final memory = DiaryMemory({}, []);
      addReceipts(memory);
      _openMemoryNotes(memory, current);
      return;
    }
    final catalogue = <DiaryEntity>[
      ...diarySuggestionCatalogue(),
      for (final m in monsterBookEntries)
        DiaryEntity('monster:${m.id}', m.nameIt, m.isNpc ? 'npc' : 'creature', [
          m.nameEn,
        ]),
      for (int i = 0; i < schedePersonaggio.length; i++)
        if (nomeSchedaPersonaggio(i).trim().isNotEmpty)
          DiaryEntity(
            'character:${diaryKey(nomeSchedaPersonaggio(i))}',
            nomeSchedaPersonaggio(i),
            'character',
          ),
    ];
    final ownerPower = scoutTotalPowerAt(schedaCorrente);
    final author = wholeCampaign
        ? activeCampaignName()
        : nomeSchedaPersonaggio(schedaCorrente);
    DiaryMemory? routeMemory;
    final inspirationLedger = memoryInspiration;
    final inspirationSheet = schedaCorrente;
    final memoryFuture =
        Future<DiaryMemory>.microtask(() {
          final memory = DiaryMemoryBuilder(english: english).build(
            documents,
            catalogue,
            campaign: wholeCampaign ? author : null,
          );
          memory.mentionCount('');
          return memory;
        }).then((memory) {
          addReceipts(memory);
          roleLedger.apply(memory, catalogue: catalogue);
          diaryKnowledgeSync.apply(
            memory,
            room: room,
            recipientTag: recipientTag,
            personal: roleLedger,
          );
          routeMemory = memory;
          if (!routeClosed && mounted) openedEyeMemory = memory;
          if (!wholeCampaign &&
              mounted &&
              identical(inspirationLedger, memoryInspiration)) {
            final personalIds = documents
                .where((doc) => doc.id.startsWith('$inspirationSheet:'))
                .map((doc) => doc.id)
                .toSet();
            final personalMemory = DiaryMemory(
              memory.entities,
              memory.relations
                  .where(
                    (relation) =>
                        personalIds.contains(relation.evidence.document.id),
                  )
                  .toList(),
            );
            final rewards = inspirationLedger.observeRewards(
              personalMemory,
              difficulty: normalizedCampaignDifficulty(),
            );
            if (rewards.isNotEmpty) {
              final rewardLog = <String>[];
              for (final type in rewards) {
                grantInspirationWithCap(type, 1, rewardLog);
              }
              aggiungiLog('Occhi della Memoria: ${rewardLog.join(', ')}');
            }
            programmaSalvataggio();
          }
          return memory;
        });
    bool writable() =>
        current() &&
        _eyeTargets(recipientTag, manage: _eyeManage).any(
          (target) => target.tag == recipientTag && target.editable,
        );
    final canEditRoles = writable();
    final masterCanEditKnowledge = canEditRoles && _eyeMaster;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => FutureBuilder<DiaryMemory>(
              future: memoryFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Scaffold(
                    appBar: AppBar(title: const Text('MAPPA DEGLI OCCHI')),
                    body: Center(
                      child: snapshot.hasError
                          ? const Text(
                              'Impossibile costruire la mappa. I Diari restano conservati.',
                            )
                          : const CircularProgressIndicator(),
                    ),
                  );
                }
                final memory = snapshot.requireData;
                return OculumEyeMemoryPage(
                  memory: memory,
                  english: english,
                  onHighlights: () {
                    if (current()) openEyeMemory(highlights: true);
                  },
                  canView: current,
                  ownerTotalPower: ownerPower,
                  statusOf: roleLedger.statusOf,
                  statusHistory: roleLedger.statusHistoryFor,
                  onStatusChanged: canEditRoles
                      ? (entity, status) async {
                          if (!writable()) return;
                          if (!roleLedger.changeStatus(
                            entity,
                            status,
                            DateTime.now(),
                          )) {
                            return;
                          }
                          if (sourceSheetIndex >= 0 &&
                              sourceSheetIndex < schedePersonaggio.length) {
                            schedePersonaggio[sourceSheetIndex]['diaryEntityRoles'] =
                                roleLedger.toJson();
                          }
                          await forzaSalvataggioImmediato(soloLocale: true);
                        }
                      : null,
                  author: author,
                  roleHistory: roleLedger.historyFor,
                  nameHistory: roleLedger.nameHistoryFor,
                  eyeRole: roleLedger.eyeOf,
                  personalEye: roleLedger.personalEyeOf,
                  onEyeChanged: canEditRoles
                      ? (entity, eyeRole) async {
                          if (!writable()) return;
                          if (!roleLedger.changeEye(entity, eyeRole)) return;
                          if (sourceSheetIndex >= 0 &&
                              sourceSheetIndex < schedePersonaggio.length) {
                            schedePersonaggio[sourceSheetIndex]['diaryEntityRoles'] =
                                roleLedger.toJson();
                          }
                          await forzaSalvataggioImmediato(soloLocale: true);
                        }
                      : null,
                  knowledgeChanges: diaryKnowledgeRevision,
                  onShareKnowledge: masterCanEditKnowledge
                      ? (entity) async {
                          if (writable() && _eyeMaster) {
                            await chooseDiaryKnowledgeRecipients(entity);
                          }
                        }
                      : null,
                  onNameChanged: canEditRoles && _eyeManage
                      ? (entity, name) async {
                          if (!writable() || !_eyeManage) return;
                          if (!roleLedger.rename(
                            entity,
                            name,
                            DateTime.now(),
                          )) {
                            return;
                          }
                          roleLedger.apply(memory, catalogue: catalogue);
                          if (sourceSheetIndex >= 0 &&
                              sourceSheetIndex < schedePersonaggio.length) {
                            schedePersonaggio[sourceSheetIndex]['diaryEntityRoles'] =
                                roleLedger.toJson();
                          }
                          await forzaSalvataggioImmediato(soloLocale: true);
                        }
                      : null,
                  onRoleChangedWithNote: canEditRoles
                      ? (entity, role, note) async {
                          if (!writable()) return;
                          if (!roleLedger.change(
                            entity,
                            role,
                            DateTime.now(),
                            note: note,
                            noteAuthor: _eyeMaster ? 'Master' : author,
                          )) {
                            return;
                          }
                          roleLedger.apply(memory, catalogue: catalogue);
                          if (sourceSheetIndex >= 0 &&
                              sourceSheetIndex < schedePersonaggio.length) {
                            schedePersonaggio[sourceSheetIndex]['diaryEntityRoles'] =
                                roleLedger.toJson();
                          }
                          await forzaSalvataggioImmediato(soloLocale: true);
                        }
                      : null,
                );
              },
            ),
          ),
        )
        .whenComplete(() {
          routeClosed = true;
          if (identical(openedEyeMemory, routeMemory)) openedEyeMemory = null;
        });
  }
  // STORIA / DIARIO
  // =====================================================

  Widget backgroundAndSkillsPage() {
    return responsivePageList(
      pageKey: 'story',
      maxColumns: 2,
      minColumnWidth: 340,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor(
          'story_root',
          sectionTitle(t('Background', 'Background')),
        ),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Storia della Scheda', 'Sheet Story'),
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'Qui puoi scrivere chi è il personaggio, cosa ha perso, cosa desidera, chi ama, chi teme e quale parte di sé sta cercando di capire.',
                  'Here you can write who the character is, what they lost, what they desire, who they love, who they fear and what part of themselves they are trying to understand.',
                ),
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Background scritto', 'Written background'),
                controller: backgroundController,
                numero: false,
                maxLines: 10,
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t(
                  'Note personali / scopo / legami / drop / lore',
                  'Personal notes / purpose / bonds / drops / lore',
                ),
                controller: notePersonaggioController,
                numero: false,
                maxLines: 5,
              ),
            ],
          ),
        ),
        if (modalitaMaster)
          gothicPanel(
            borderColor: tertiaryColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Sessione Master', 'Master Session'),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                smallInfoText(
                  t(
                    'Note della sessione della campagna. Compaiono qui solo quando la Modalita Master e attiva nelle impostazioni o all ingresso.',
                    'Campaign session notes. They appear here only when Master Mode is enabled in settings or at entry.',
                  ),
                ),
                const SizedBox(height: 12),
                campoTesto(
                  label: t('Sessione scritta', 'Written session'),
                  controller: masterSessionController,
                  numero: false,
                  maxLines: 8,
                ),
              ],
            ),
          ),
        sectionTitle(
          '${t('Diario di', 'Diary of')} ${nomeSchedaPersonaggio(schedaCorrente)}',
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              storyActiveDiaryMarker(),
              OutlinedButton.icon(
                onPressed: () => openEyeMemory(),
                icon: const Icon(Icons.visibility),
                label: const Text('Mappa degli Occhi'),
              ),
              const SizedBox(height: 12),
              smallInfoText(
                t(
                  'Il diario è una parte meccanica e narrativa. Scrivere ricordi, paure, sogni, traumi, promesse e decisioni importanti può dare Ispirazioni. Non serve scrivere tanto: serve scrivere qualcosa che abbia peso.',
                  'The diary is both narrative and mechanical. Writing memories, fears, dreams, traumas, promises and important decisions can grant Inspirations. It does not need to be long: it needs to matter.',
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: aggiungiPaginaDiario,
                icon: const Icon(Icons.edit_note),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tertiaryColor,
                  foregroundColor: tertiaryColor.computeLuminance() > 0.45
                      ? Colors.black
                      : Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                label: Text(
                  t(
                    'Aggiungi pagina diario e +1 Ispirazione',
                    'Add diary page and +1 Inspiration',
                  ),
                ),
              ),
            ],
          ),
        ),
        for (int i = 0; i < diarioPagine.length; i++)
          gothicPanel(
            padding: EdgeInsets.zero,
            borderColor: primaryColor.withValues(alpha: 0.75),
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: sheetExpansionKey('diary_page_$i'),
                initiallyExpanded: false,
                iconColor: primaryColor,
                collapsedIconColor: primaryColor,
                title: Text(
                  '${t('Pagina Diario', 'Diary Page')} ${i + 1}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  cleanUiText(
                    diarioPagine[i].trim().isEmpty
                        ? t('Vuota', 'Empty')
                        : diarioPagine[i],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                children: [
                  campoModello(
                    fieldKey: ValueKey(
                      'diary_page_${currentSheetScrollId()}_${i}_text',
                    ),
                    label: t('Testo diario', 'Diary text'),
                    initialValue: diarioPagine[i],
                    onChanged: (value) => diarioPagine[i] = value,
                    maxLines: 7,
                    narrativeText: true,
                  ),
                  smallInfoText(
                    t(
                      'Memoria permanente: questa pagina non viene eliminata.',
                      'Permanent memory: this page is not deleted.',
                    ),
                    color: tertiaryColor,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget backgroundAndSkillsPageEfficient() {
    final diaryTitleIndex = modalitaMaster ? 5 : 4;
    final headerBuilders = <WidgetBuilder>[
      (_) => functionAnchor(
        'story_root',
        sectionTitle(t('Background', 'Background')),
      ),
      (_) => storyConstellationPanel(),
      (_) => storyBackgroundPanelEfficient(),
      if (modalitaMaster) (_) => storyMasterPanelEfficient(),
      (_) => storyOnlineSessionNotesPanel(),
      (_) => sectionTitle(
        '${t('Diario di', 'Diary of')} ${nomeSchedaPersonaggio(schedaCorrente)}',
      ),
      (_) => storyDiaryIntroPanelEfficient(),
    ];

    final builders = <WidgetBuilder>[
      ...headerBuilders,
      for (int i = 0; i < journalEntries.length; i++)
        (_) {
          final diaryIndex = i;
          return RepaintBoundary(
            key: ValueKey('diary_tile_${currentSheetScrollId()}_$diaryIndex'),
            child: storyDiaryDatabaseTile(diaryIndex),
          );
        },
    ];

    return responsivePageBuilder(
      pageKey: 'story',
      builders: builders,
      fullWidthIndexes: <int>{0, 1, diaryTitleIndex},
      maxColumns: 2,
      minColumnWidth: 340,
      cacheExtent: 420,
    );
  }

  Widget storyBackgroundPanelEfficient() {
    return gothicPanel(
      borderColor: primaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Storia della Scheda', 'Sheet Story'),
            style: TextStyle(
              color: primaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Qui puoi scrivere chi e il personaggio, cosa ha perso, cosa desidera, chi ama, chi teme e quale parte di se sta cercando di capire.',
              'Here you can write who the character is, what they lost, what they desire, who they love, who they fear and what part of themselves they are trying to understand.',
            ),
          ),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Background scritto', 'Written background'),
            controller: backgroundController,
            numero: false,
            maxLines: 10,
          ),
          const SizedBox(height: 12),
          campoTesto(
            label: t(
              'Note personali / scopo / legami / drop / lore',
              'Personal notes / purpose / bonds / drops / lore',
            ),
            controller: notePersonaggioController,
            numero: false,
            maxLines: 5,
          ),
        ],
      ),
    );
  }

  Widget storyMasterPanelEfficient() {
    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Sessione Master', 'Master Session'),
            style: TextStyle(
              color: tertiaryColor,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Note della sessione della campagna. Compaiono qui solo quando la Modalita Master e attiva nelle impostazioni o all ingresso.',
              'Campaign session notes. They appear here only when Master Mode is enabled in settings or at entry.',
            ),
          ),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Sessione scritta', 'Written session'),
            controller: masterSessionController,
            numero: false,
            maxLines: 8,
          ),
        ],
      ),
    );
  }

  Widget storyDiaryIntroPanelEfficient() {
    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          storyActiveDiaryMarker(),
          const SizedBox(height: 12),
          smallInfoText(
            t(
              'Database permanente dei diari della scheda. Tutte le voci sono visibili e modificabili solo in questa pagina; il testo viene conservato esattamente, inclusi accenti, simboli e ritorni a capo.',
              'Permanent database for this sheet diary. Every entry is visible and editable only on this page; text is preserved exactly, including accents, symbols and line breaks.',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: aggiungiPaginaDiario,
                icon: const Icon(Icons.edit_note),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tertiaryColor,
                  foregroundColor: tertiaryColor.computeLuminance() > 0.45
                      ? Colors.black
                      : Colors.white,
                ),
                label: Text(
                  t('Nuova pagina + ricompensa', 'New page + reward'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: aggiungiVoceDatabaseDiario,
                icon: const Icon(Icons.add_box_outlined),
                label: Text(
                  t('Nuova voce senza ricompensa', 'New entry without reward'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => openEyeMemory(),
                icon: const Icon(Icons.visibility),
                label: const Text('Mappa degli Occhi'),
              ),
              _memoryHighlightsButton(),
              if (_eyeManage)
                OutlinedButton.icon(
                  onPressed: () => openEyeMemory(campaign: true),
                  icon: const Icon(Icons.hub_outlined),
                  label: const Text('Memoria della campagna'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Collega nomi con [[nome]] o [[luogo:Bosco Nero]], [[png:Arven]], [[oggetto:Sigillo]], [[missione:La torre]]. Le memorie vengono ricavate dal testo; gli esiti ambigui restano incerti.',
          ),
        ],
      ),
    );
  }

  Widget storyActiveDiaryMarker() {
    final characterName = nomeSchedaPersonaggio(schedaCorrente).trim();
    final shownName = characterName.isEmpty
        ? t('Personaggio senza nome', 'Unnamed character')
        : characterName;
    return Semantics(
      label: t(
        'Diario attivo di $shownName. Gli altri diari sono nascosti.',
        'Active diary of $shownName. Other diaries are hidden.',
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: tertiaryColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: tertiaryColor.withValues(alpha: 0.72),
            width: 1.4,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tertiaryColor.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.menu_book_outlined, color: tertiaryColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shownName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tertiaryColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t(
                      'DIARIO DELLA SCHEDA IN USO • Gli altri sono nascosti',
                      'DIARY OF THE ACTIVE SHEET • Others are hidden',
                    ),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.visibility_off_outlined, color: tertiaryColor),
          ],
        ),
      ),
    );
  }

  Widget storyDiaryDatabaseTile(int i) {
    final entry = journalEntries[i];
    return gothicPanel(
      padding: EdgeInsets.zero,
      borderColor: primaryColor.withValues(alpha: 0.75),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: sheetExpansionKey('journal_database_entry_$i'),
          initiallyExpanded: false,
          iconColor: primaryColor,
          collapsedIconColor: primaryColor,
          title: Text(
            entry.title.isEmpty
                ? '${t('Voce Diario', 'Diary Entry')} ${i + 1}'
                : entry.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primaryColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            entry.description.isEmpty ? t('Vuota', 'Empty') : entry.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          children: [
            campoModello(
              fieldKey: ValueKey(
                'journal_${currentSheetScrollId()}_${i}_diary',
              ),
              label: t('Nome del Diario / raccolta', 'Diary / collection name'),
              initialValue: entry.diaryName,
              narrativeText: true,
              onChanged: (value) => entry.diaryName = value,
            ),
            const SizedBox(height: 10),
            campoModello(
              fieldKey: ValueKey(
                'journal_${currentSheetScrollId()}_${i}_title',
              ),
              label: t('Titolo', 'Title'),
              initialValue: entry.title,
              narrativeText: true,
              onChanged: (value) => entry.title = value,
            ),
            const SizedBox(height: 10),
            campoModello(
              fieldKey: ValueKey(
                'journal_${currentSheetScrollId()}_${i}_description',
              ),
              label: t('Testo diario', 'Diary text'),
              initialValue: entry.description,
              onChanged: (value) {
                entry.description = value;
                final legacyIndex = entry.legacyPageIndex;
                if (legacyIndex != null &&
                    legacyIndex >= 0 &&
                    legacyIndex < diarioPagine.length) {
                  diarioPagine[legacyIndex] = value;
                }
                awardDiaryLinkInspiration();
              },
              maxLines: 7,
              narrativeText: true,
              diaryCatalogue: diarySuggestionCatalogue(),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final fields = <Widget>[
                  campoModello(
                    fieldKey: ValueKey(
                      'journal_${currentSheetScrollId()}_${i}_day',
                    ),
                    label: t('Giorno ciclo', 'Cycle day'),
                    initialValue: '${entry.cycleDay}',
                    narrativeText: true,
                    onChanged: (value) {
                      entry.cycleDay = int.tryParse(value) ?? entry.cycleDay;
                    },
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  campoModello(
                    fieldKey: ValueKey(
                      'journal_${currentSheetScrollId()}_${i}_phase',
                    ),
                    label: t('Fase', 'Phase'),
                    initialValue: entry.phase,
                    narrativeText: true,
                    onChanged: (value) => entry.phase = value,
                  ),
                  campoModello(
                    fieldKey: ValueKey(
                      'journal_${currentSheetScrollId()}_${i}_location',
                    ),
                    label: t('Luogo', 'Location'),
                    initialValue: entry.location,
                    narrativeText: true,
                    onChanged: (value) => entry.location = value,
                  ),
                ];
                if (constraints.maxWidth < 620) {
                  return Column(
                    children: [
                      for (
                        int fieldIndex = 0;
                        fieldIndex < fields.length;
                        fieldIndex++
                      ) ...[
                        fields[fieldIndex],
                        if (fieldIndex + 1 < fields.length)
                          const SizedBox(height: 10),
                      ],
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (
                      int fieldIndex = 0;
                      fieldIndex < fields.length;
                      fieldIndex++
                    ) ...[
                      Expanded(child: fields[fieldIndex]),
                      if (fieldIndex + 1 < fields.length)
                        const SizedBox(width: 10),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            smallInfoText(
              t(
                'Voce permanente: non esiste alcun comando di eliminazione.',
                'Permanent entry: no delete command is available.',
              ),
              color: tertiaryColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget storyDiaryPageTileEfficient(int i) {
    return gothicPanel(
      padding: EdgeInsets.zero,
      borderColor: primaryColor.withValues(alpha: 0.75),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: sheetExpansionKey('diary_page_$i'),
          initiallyExpanded: false,
          iconColor: primaryColor,
          collapsedIconColor: primaryColor,
          title: Text(
            '${t('Pagina Diario', 'Diary Page')} ${i + 1}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: primaryColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            cleanUiText(
              diarioPagine[i].trim().isEmpty
                  ? t('Vuota', 'Empty')
                  : diarioPagine[i],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          children: [
            campoModello(
              fieldKey: ValueKey(
                'diary_page_${currentSheetScrollId()}_${i}_text',
              ),
              label: t('Testo diario', 'Diary text'),
              initialValue: diarioPagine[i],
              onChanged: (value) => diarioPagine[i] = value,
              maxLines: 7,
              narrativeText: true,
              diaryCatalogue: diarySuggestionCatalogue(),
            ),
            smallInfoText(
              t(
                'Memoria permanente: questa pagina non viene eliminata.',
                'Permanent memory: this page is not deleted.',
              ),
              color: tertiaryColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget skillBonusCreateFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        smallInfoText(
          t(
            'Bonus opzionali applicati quando la Skill è equipaggiata.',
            'Optional bonuses applied when the Skill is equipped.',
          ),
          color: tertiaryColor,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: campoTesto(
                label: t('Resilienza +', 'Resilience +'),
                controller: skillResController,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoTesto(
                label: t('Volontà +', 'Will +'),
                controller: skillVolController,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoTesto(
                label: 'Materia +',
                controller: skillMatController,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoTesto(
                label: 'Oculum +',
                controller: skillOcuController,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoTesto(
                label: t('Danni +', 'Damage +'),
                controller: skillDanniController,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoTesto(
                label: t('Difesa +', 'Defense +'),
                controller: skillDifesaController,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget skillBonusEditFields(CharacterSkill skill) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        smallInfoText(
          t(
            'Questi bonus entrano nel calcolo solo quando la Skill è equipaggiata.',
            'These bonuses are counted only while the Skill is equipped.',
          ),
          color: tertiaryColor,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: t('Resilienza +', 'Resilience +'),
                initialValue: '${skill.resilienza}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  if (skill.equipaggiata) {
                    applicaBonusAttuali(resilienza: nuovo - skill.resilienza);
                  }
                  skill.resilienza = nuovo;
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: t('Volontà +', 'Will +'),
                initialValue: '${skill.volonta}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  if (skill.equipaggiata) {
                    applicaBonusAttuali(volonta: nuovo - skill.volonta);
                  }
                  skill.volonta = nuovo;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: 'Materia +',
                initialValue: '${skill.materia}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  if (skill.equipaggiata) {
                    applicaBonusAttuali(materia: nuovo - skill.materia);
                  }
                  skill.materia = nuovo;
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: 'Oculum +',
                initialValue: '${skill.oculum}',
                onChanged: (value) {
                  final nuovo = readIntValue(value);
                  if (skill.equipaggiata) {
                    applicaBonusAttuali(oculum: nuovo - skill.oculum);
                  }
                  skill.oculum = nuovo;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: campoModello(
                label: t('Danni +', 'Damage +'),
                initialValue: '${skill.danni}',
                onChanged: (value) => skill.danni = readIntValue(value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: campoModello(
                label: t('Difesa +', 'Defense +'),
                initialValue: '${skill.difesa}',
                onChanged: (value) => skill.difesa = readIntValue(value),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void syncSkillLegacyFromForm(CharacterSkill skill, int formIndex) {
    if (formIndex == 0) {
      skill.syncLegacyFromFirstForm();
    }
  }

  Future<void> confermaEliminaFormaSkill(
    CharacterSkill skill,
    int formIndex,
  ) async {
    skill.ensureForms();
    if (skill.forme.length <= 1) {
      setState(() {
        risultato = t(
          'Non puoi eliminare l unica forma rimasta.',
          'You cannot delete the only remaining form.',
        );
        aggiungiLog(risultato);
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: backgroundMidColor,
        title: Text(t('Elimina forma?', 'Delete form?')),
        content: Text(
          t(
            'La forma verra rimossa dalla Skill senza toccare le altre forme.',
            'The form will be removed from the Skill without touching the other forms.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t('Annulla', 'Cancel')),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              foregroundColor: Colors.white,
            ),
            label: Text(t('Elimina', 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    setState(() {
      skill.forme.removeAt(formIndex);
      skill.ensureForms();
      risultato = t('Forma eliminata.', 'Form deleted.');
      aggiungiLog(risultato);
    });
    programmaSalvataggio();
  }

  Widget skillFormTextField({
    required CharacterSkill skill,
    required CharacterSkillForm form,
    required int formIndex,
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
    int maxLines = 1,
    bool enableCommandAutocomplete = true,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? helper,
    bool showCommandHelp = false,
  }) {
    return campoModello(
      label: label,
      initialValue: value,
      maxLines: maxLines,
      enableCommandAutocomplete: enableCommandAutocomplete,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      helper: helper,
      showCommandHelp: showCommandHelp,
      onChanged: (value) {
        onChanged(value);
        syncSkillLegacyFromForm(skill, formIndex);
      },
    );
  }

  String skillFormDisplayName(CharacterSkillForm form, int formIndex) {
    return form.nome.trim().isEmpty
        ? 'Forma ${formIndex + 1}'
        : form.nome.trim();
  }

  bool applicaUsoFormaSkill({
    required CharacterSkill skill,
    required int skillIndex,
    required CharacterSkillForm expectedForm,
    required int formIndex,
    required int oculumImmesso,
    required int minimoScelto,
    required int massimoScelto,
    required bool limitsChanged,
  }) {
    skill.ensureForms();
    if (skillIndex < 0 ||
        skillIndex >= skills.length ||
        !identical(skills[skillIndex], skill) ||
        formIndex < 0 ||
        formIndex >= skill.forme.length ||
        !identical(skill.forme[formIndex], expectedForm)) {
      return false;
    }
    final form = skill.forme[formIndex];
    final formName = skillFormDisplayName(form, formIndex);
    final tracksOculumUse =
        minimoScelto > 0 || massimoScelto > 0 || oculumImmesso > 0;
    final availableBefore = oculumTotale();
    final maximumBefore = max(0, massimoScelto);
    final nextInitial = formIndex + 1 < skill.forme.length
        ? skill.forme[formIndex + 1].oculumMassimoMaestriaIniziale
        : 0;
    final masteryLimitBefore = limitsChanged
        ? max(maximumBefore, nextInitial > 0 ? nextInitial : maximumBefore + 10)
        : form.aumentoMassimoOculumAttivo
        ? oculumSkillMasteryGrowthLimit(skill, formIndex)
        : maximumBefore;
    final limits = OculumSkillUseLimits(
      minimum: minimoScelto,
      maximum: massimoScelto,
      available: availableBefore,
    );
    if (!limits.accepts(oculumImmesso)) return false;
    final masteryPreview = OculumSkillMasteryPreview(
      minimum: minimoScelto,
      currentMaximum: maximumBefore,
      growthLimit: masteryLimitBefore,
      selected: oculumImmesso,
      validSelection: true,
    );
    final isHighLearnedForm = formIndex >= max(0, skill.forme.length - 2);
    final atQuarterHp = hpCorrenti() <= sogliaStatoForzaHp();
    final applyHalfResourceFatigue =
        oculumImmesso > 0 &&
        oculumShouldApplyHalfResourceFatigue(
          before: availableBefore,
          after: availableBefore - oculumImmesso,
          maximum: oculumMassimo(),
        );
    var oculumChanged = false;
    var learningTitleCreated = false;
    final nextForm = formIndex + 1 < skill.forme.length
        ? skill.forme[formIndex + 1]
        : null;
    final learningTitleThreshold = nextForm == null
        ? 0
        : max(
            0,
            nextForm.oculumMassimoMaestriaIniziale > 0
                ? nextForm.oculumMassimoMaestriaIniziale
                : nextForm.oculumMassimoUtilizzabile,
          );

    setState(() {
      if (limitsChanged) {
        form.oculumMinimoUtilizzabile = max(0, minimoScelto);
        form.oculumMassimoUtilizzabile = maximumBefore;
        form.oculumMassimoMaestriaIniziale = maximumBefore;
        form.oculumLimitiConfiguratiManualmente = true;
      }
      if (oculumImmesso > 0) {
        spendOculum(oculumImmesso, scheduleSave: false);
        adjustRecordedStatSpentFromDelta('oculum', -oculumImmesso);
        oculumChanged = true;
      }
      if (masteryPreview.appliedIncrease > 0) {
        form.oculumMassimoUtilizzabile = masteryPreview.newMaximum;
      }
      if (learningTitleThreshold > 0 &&
          form.oculumMassimoUtilizzabile >= learningTitleThreshold) {
        learningTitleCreated = creaTitoloApprendimentoAutomatico(
          chiaveSistema:
              'learning_title_skill_${skillIndex}_form_${formIndex + 1}',
          skillName: skill.nome,
          formName: nextForm?.nome ?? '',
        );
      }
      final parts = <String>[
        t('Forma skill usata', 'Skill form used'),
        '${skill.nome.trim().isEmpty ? t('Skill senza nome', 'Unnamed skill') : skill.nome.trim()} - $formName',
      ];
      if (tracksOculumUse) {
        parts.add(
          '${t('Oculum immesso', 'Oculum invested')}: $oculumImmesso '
          '(${t('rimanente', 'remaining')}: ${oculumTotale()})',
        );
        parts.add(
          '${t('Maestria', 'Mastery')}: '
          '+${masteryPreview.appliedIncrease} '
          '(${form.oculumMinimoUtilizzabile}/'
          '${form.oculumMassimoUtilizzabile})',
        );
        if (form.oculumMassimoUtilizzabile >= masteryLimitBefore) {
          parts.add(
            t('Massimale di Maestria raggiunto', 'Mastery maximum reached'),
          );
        }
      }
      if (applyHalfResourceFatigue) {
        final svenimento = modificaCenereControllata(1);
        parts.add(
          t(
            'Cenere/Fatica +1: Oculum usato sotto il 50%.',
            'Ash/Fatigue +1: Oculum used below 50%.',
          ),
        );
        if (svenimento != null) parts.add(svenimento);
      }
      if (form.costo.trim().isNotEmpty) {
        parts.add('${t('Costo', 'Cost')}: ${form.costo.trim()}');
      }
      if (form.cooldown.trim().isNotEmpty) {
        parts.add('Cooldown: ${form.cooldown.trim()}');
      }
      if (learningTitleCreated) {
        parts.add(
          t(
            'Creato un Titolo d’Apprendimento modificabile nella sezione Titoli.',
            'An editable Learning Title was created in the Titles section.',
          ),
        );
      }

      if (atQuarterHp && isHighLearnedForm) {
        final svenimento = modificaCenereControllata(1);
        parts.add(
          t(
            'A un quarto HP o meno, usare una forma alta imparata aggiunge +1 Cenere.',
            'At one quarter HP or lower, using a high learned form adds +1 Ash.',
          ),
        );
        if (svenimento != null) parts.add(svenimento);
      }

      risultato = parts.join('\n');
      ultimoEventoRiposo = risultato;
      aggiungiLog(risultato);
      form.cooldownStrutturato?.activate();
    });
    if (oculumChanged) {
      invalidateDerivedDataCaches(notifyHiddenEyeCards: false);
      scheduleHiddenEyeDerivedCardsRefresh();
      scheduleRealtimeOculumChanged();
      recordCurrentOculumProgress();
    }
    if (limitsChanged || masteryPreview.appliedIncrease > 0) {
      recordSkillFormOculumProgress(skillIndex, formIndex);
    }
    recordSkillActivationSpent(
      skillFormActivationKey(skillIndex, formIndex),
      <String, num>{'oculum': oculumImmesso},
    );
    final effects =
        oculumResolveAbilityEffects(
              form.effettiStrutturati,
              '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.cura}\n${form.difesa}',
              subtraits: hiddenEyeStats,
              investedOculum: true,
              legacyQuickCommands: true,
            )
            .map(
              (effect) => effect.id == 'role:Bastione:defense'
                  ? (OculumStructuredEffect.fromJson(effect.toJson())
                      ..valueExpression = '${difesa()}')
                  : effect,
            )
            .toList();
    final structuredMessages = applyStructuredEffectsOnActivation(
      effects,
      source:
          '${skill.nome.trim().isEmpty ? t('Skill senza nome', 'Unnamed skill') : skill.nome.trim()} - $formName',
      sourceCooldown: form.cooldownStrutturato,
      spentResources: <String, num>{'oculum': oculumImmesso},
    );
    if (structuredMessages.isNotEmpty) {
      setState(() {
        risultato +=
            '\n${t('Effetti attivati', 'Activated effects')}:\n'
            '${structuredMessages.join('\n')}';
        ultimoEventoRiposo = risultato;
        aggiungiLog(risultato);
      });
    }
    final deactivated = deactivateUsedSingleAttackSkill(skill, form, effects);
    programmaSalvataggio(invalidateCaches: !oculumChanged || deactivated);
    return true;
  }

  String skillOculumValidationMessage(
    OculumSkillUseLimits limits,
    int? selected,
  ) {
    if (!limits.configurationValid) {
      return t(
        'Limiti Oculum non validi: il massimo deve essere almeno pari al minimo.',
        'Invalid Oculum limits: maximum must be at least the minimum.',
      );
    }
    if (!limits.hasEnoughOculum) {
      return t(
        'Oculum insufficiente: servono almeno ${limits.safeMinimum} punti.',
        'Not enough Oculum: at least ${limits.safeMinimum} points are required.',
      );
    }
    if (selected == null) {
      return t('Inserisci un numero intero valido.', 'Enter a valid integer.');
    }
    if (selected < limits.safeMinimum) {
      return t(
        'Il valore minimo è ${limits.safeMinimum}.',
        'The minimum is ${limits.safeMinimum}.',
      );
    }
    if (selected > limits.effectiveMaximum) {
      return t(
        'Il massimo disponibile è ${limits.effectiveMaximum}.',
        'The available maximum is ${limits.effectiveMaximum}.',
      );
    }
    return '';
  }

  Future<void> usaFormaSkill(
    CharacterSkill skill,
    int skillIndex,
    int formIndex,
  ) async {
    if (skill.thresholdData.isNotEmpty) {
      await useStatThresholdSkill(skill);
      return;
    }
    skill.ensureForms();
    if (skill.nonEvolvibile && skill.scrollData['authoredSkill'] is! Map) {
      await useScrollAbility(skill.scrollData);
      return;
    }
    if (formIndex < 0 || formIndex >= skill.forme.length) return;
    final form = skill.forme[formIndex];
    final structuredCooldown = form.cooldownStrutturato;
    if (!progressionRequirementsMet(form.unlockRequirements)) {
      aggiungiLog(
        '${skill.nome}: requisiti non raggiunti — ${oculumSkillRequirementDescription(form.unlockRequirements)}',
      );
      return;
    }
    if (skill.passiva || form.tipo.toLowerCase().contains('passiv')) {
      aggiungiLog(
        '${skill.nome}: passiva automatica, nessun costo di attivazione.',
      );
      return;
    }
    if (_isNecthrallBindForm(form)) {
      await selectNecthrallBind(skill, form);
      return;
    }
    if (skill.id == oculumOculumTheftKind) {
      if (leggiNumero(livelloController) < readIntValue(form.livello)) {
        aggiungiLog('${skill.nome}: richiede livello ${form.livello}.');
        return;
      }
      if (structuredCooldown?.ready == false) {
        aggiungiLog(
          '${skill.nome}: ricarica ${structuredCooldown!.remaining} ${structuredCooldown.unit}.',
        );
        return;
      }
      await useLearnedOculumTheft(skill, formIndex);
      return;
    }
    final elementalSphere = oculumIsElementalSphereForm(form);
    if (elementalSphere &&
        (!currentCombatIsActive() ||
            outsideFight ||
            onlineAttackTokens().isEmpty)) {
      aggiungiLog(
        'La Sfera elementale richiede un Fight con un bersaglio disponibile.',
      );
      return;
    }
    final effectiveCost = elementalSphere
        ? effectiveElementalSphereCost(form)
        : oculumCharacterSkillFormCost(form);
    if (effectiveCost != null) {
      if (leggiNumero(livelloController) < readIntValue(form.livello)) {
        aggiungiLog('${skill.nome}: richiede livello ${form.livello}.');
        return;
      }
      final effects = oculumResolveAbilityEffects(
        form.effettiStrutturati,
        '${form.descrizione}\n${form.effetto}\n${form.buff}\n${form.danni}\n${form.cura}\n${form.difesa}',
        subtraits: hiddenEyeStats,
        investedOculum: true,
        legacyQuickCommands: true,
      );
      final used = await useConfiguredAbility(
        source: '${skill.nome} / ${form.nome}',
        effects: effects,
        cost: effectiveCost,
        cooldown: structuredCooldown,
        turnResourceOverride: form.azioneGratuita ? 'azione_gratuita' : null,
        valid: () => skills.contains(skill) && skill.forme.contains(form),
      );
      if (!used) return;
      final deactivated = deactivateUsedSingleAttackSkill(skill, form, effects);
      if (form.effettiStrutturati.any(
        (effect) =>
            effect.type == 'planar' &&
            const {
              'speed_increase',
              'rabbit_hat',
              'plasma_matter_recharge',
              'mask_serious_punch',
              'mask_blue_volley',
              'mask_angelic_arrows',
              'mask_solar_arrows',
              'mask_shadow_form',
              'mask_shadow_teleport',
            }.contains(effect.target),
      )) {
        for (final sibling in skill.forme) {
          if (sibling.cooldownStrutturato != null &&
              structuredCooldown != null) {
            sibling.cooldownStrutturato!.remaining =
                structuredCooldown.remaining;
          }
        }
        programmaSalvataggio();
      } else if (deactivated) {
        programmaSalvataggio();
      }
      return;
    }
    if (structuredCooldown != null && !structuredCooldown.ready) {
      setState(() {
        risultato =
            '${t('Skill in cooldown', 'Skill on cooldown')}: '
            '${structuredCooldown.remaining} ${structuredCooldown.unit}.';
        aggiungiLog(risultato);
      });
      return;
    }
    if (skillOculumUseDialogOpen || !mounted) return;

    skillOculumUseDialogOpen = true;
    final initialMinimum = max(0, form.oculumMinimoUtilizzabile);
    final initialMaximum = max(0, form.oculumMassimoUtilizzabile);
    final controller = TextEditingController(text: initialMinimum.toString());
    final minimumController = TextEditingController(text: '$initialMinimum');
    final maximumController = TextEditingController(text: '$initialMaximum');
    final confirmationGuard = OculumSingleConfirmationGuard();
    String transientError = '';
    try {
      await oculumShowDialogUntilClosed<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setLocalState) => AnimatedBuilder(
            animation: currentOculumController,
            builder: (context, _) {
              final localMinimum =
                  oculumParseSkillUseAmount(minimumController.text) ?? 0;
              final localMaximum =
                  oculumParseSkillUseAmount(maximumController.text) ?? 0;
              final limits = OculumSkillUseLimits(
                minimum: localMinimum,
                maximum: localMaximum,
                available: oculumTotale(),
              );
              final selected = oculumParseSkillUseAmount(controller.text);
              final limitsChanged =
                  localMinimum != initialMinimum ||
                  localMaximum != initialMaximum;
              final nextInitial = formIndex + 1 < skill.forme.length
                  ? skill.forme[formIndex + 1].oculumMassimoMaestriaIniziale
                  : 0;
              final masteryLimit = !form.aumentoMassimoOculumAttivo
                  ? localMaximum
                  : limitsChanged
                  ? max(
                      localMaximum,
                      nextInitial > 0 ? nextInitial : localMaximum + 10,
                    )
                  : oculumSkillMasteryGrowthLimit(skill, formIndex);
              final masteryPreview = OculumSkillMasteryPreview(
                minimum: limits.safeMinimum,
                currentMaximum: limits.safeMaximum,
                growthLimit: masteryLimit,
                selected: selected,
                validSelection: limits.accepts(selected),
              );
              final maxPreview = OculumSkillMasteryPreview(
                minimum: limits.safeMinimum,
                currentMaximum: limits.safeMaximum,
                growthLimit: masteryLimit,
                selected: limits.effectiveMaximum,
                validSelection: limits.accepts(limits.effectiveMaximum),
              );
              final validation = transientError.isNotEmpty
                  ? transientError
                  : skillOculumValidationMessage(limits, selected);
              final canConfirm =
                  limits.accepts(selected) && !confirmationGuard.started;
              final remaining = selected == null
                  ? limits.safeAvailable
                  : max(0, limits.safeAvailable - selected);

              void changeSelected(int delta) {
                final base = selected ?? limits.safeMinimum;
                final next = (base + delta)
                    .clamp(limits.safeMinimum, limits.effectiveMaximum)
                    .toInt();
                setLocalState(() {
                  transientError = '';
                  controller.text = next.toString();
                  controller.selection = TextSelection.collapsed(
                    offset: controller.text.length,
                  );
                });
              }

              void useMaximum() {
                if (limits.effectiveMaximum < limits.safeMinimum) return;
                setLocalState(() {
                  transientError = '';
                  controller.text = '${limits.effectiveMaximum}';
                  controller.selection = TextSelection.collapsed(
                    offset: controller.text.length,
                  );
                });
              }

              return AlertDialog(
                backgroundColor: backgroundMidColor,
                title: Text(
                  skill.nome.trim().isEmpty
                      ? t('Usa Skill', 'Use Skill')
                      : skill.nome.trim(),
                ),
                content: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t('Forma', 'Form')}: '
                          '${skillFormDisplayName(form, formIndex)}',
                          style: TextStyle(
                            color: tertiaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${t('Oculum disponibile', 'Available Oculum')}: '
                          '${limits.safeAvailable}',
                        ),
                        if (limits.unlimited)
                          Text(
                            t(
                              '0/0: nessun limite, puoi spendere fino a ${limits.safeAvailable} Oculum.',
                              '0/0: no limit, you can spend up to ${limits.safeAvailable} Oculum.',
                            ),
                            style: TextStyle(color: tertiaryColor),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: minimumController,
                                enabled: !confirmationGuard.started,
                                keyboardType: TextInputType.number,
                                inputFormatters:
                                    oculumNonNegativeIntegerFormatters,
                                decoration: fieldDecoration(
                                  t('Minimo', 'Minimum'),
                                ),
                                onChanged: (_) => setLocalState(() {
                                  transientError = '';
                                }),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: maximumController,
                                enabled: !confirmationGuard.started,
                                keyboardType: TextInputType.number,
                                inputFormatters:
                                    oculumNonNegativeIntegerFormatters,
                                decoration: fieldDecoration(
                                  t('Massimo attuale', 'Current maximum'),
                                ),
                                onChanged: (_) => setLocalState(() {
                                  transientError = '';
                                }),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            IconButton(
                              tooltip: t('Diminuisci', 'Decrease'),
                              onPressed:
                                  limits.effectiveMaximum >=
                                          limits.safeMinimum &&
                                      selected != null &&
                                      selected > limits.safeMinimum
                                  ? () => changeSelected(-1)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Expanded(
                              child: TextField(
                                controller: controller,
                                enabled: !confirmationGuard.started,
                                keyboardType: TextInputType.number,
                                inputFormatters:
                                    oculumNonNegativeIntegerFormatters,
                                textAlign: TextAlign.center,
                                decoration:
                                    fieldDecoration(
                                      t(
                                        'Oculum selezionato',
                                        'Selected Oculum',
                                      ),
                                    ).copyWith(
                                      suffixIcon: TextButton(
                                        onPressed:
                                            limits.effectiveMaximum >=
                                                limits.safeMinimum
                                            ? useMaximum
                                            : null,
                                        child: const Text('MAX'),
                                      ),
                                    ),
                                onChanged: (_) => setLocalState(() {
                                  transientError = '';
                                }),
                              ),
                            ),
                            IconButton(
                              tooltip: t('Aumenta', 'Increase'),
                              onPressed:
                                  limits.effectiveMaximum >=
                                          limits.safeMinimum &&
                                      selected != null &&
                                      selected < limits.effectiveMaximum
                                  ? () => changeSelected(1)
                                  : null,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        Text(
                          'MAX: +${maxPreview.appliedIncrease} ${t('Maestria', 'Mastery')}',
                          style: TextStyle(
                            color: maxPreview.appliedIncrease == 2
                                ? tertiaryColor
                                : Colors.grey.shade300,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${t('Oculum rimanente', 'Remaining Oculum')}: '
                          '$remaining',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${t('Aumento previsto', 'Expected increase')}: '
                          '+${masteryPreview.appliedIncrease}',
                        ),
                        Text(
                          '${t('Nuovo massimo previsto', 'Expected new maximum')}: '
                          '${masteryPreview.newMaximum}',
                        ),
                        Text(
                          '${t('Limite Forma successiva', 'Next Form limit')}: '
                          '$masteryLimit',
                        ),
                        Text(
                          masteryPreview.reached
                              ? t(
                                  'Massimale di Maestria raggiunto',
                                  'Mastery maximum reached',
                                )
                              : t(
                                  'Maestria in crescita',
                                  'Mastery progressing',
                                ),
                          style: TextStyle(
                            color: masteryPreview.reached
                                ? tertiaryColor
                                : Colors.grey.shade300,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (validation.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            validation,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: confirmationGuard.started
                        ? null
                        : () => Navigator.pop(dialogContext),
                    child: Text(t('Annulla', 'Cancel')),
                  ),
                  ElevatedButton.icon(
                    onPressed: canConfirm
                        ? () {
                            if (!confirmationGuard.tryStart()) return;
                            final liveSelected = oculumParseSkillUseAmount(
                              controller.text,
                            );
                            final applied =
                                liveSelected != null &&
                                applicaUsoFormaSkill(
                                  skill: skill,
                                  skillIndex: skillIndex,
                                  expectedForm: form,
                                  formIndex: formIndex,
                                  oculumImmesso: liveSelected,
                                  minimoScelto: localMinimum,
                                  massimoScelto: localMaximum,
                                  limitsChanged: limitsChanged,
                                );
                            if (applied) {
                              Navigator.pop(dialogContext);
                              return;
                            }
                            confirmationGuard.release();
                            setLocalState(() {
                              transientError = t(
                                'La Forma o l’Oculum disponibile sono cambiati. Controlla il valore e riprova.',
                                'The Form or available Oculum changed. Check the value and try again.',
                              );
                            });
                          }
                        : null,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(t('Conferma', 'Confirm')),
                  ),
                ],
              );
            },
          ),
        ),
      );
    } finally {
      skillOculumUseDialogOpen = false;
      controller.dispose();
      minimumController.dispose();
      maximumController.dispose();
    }
  }

  Widget skillFormEditorTile(
    CharacterSkill skill,
    int skillIndex,
    int formIndex,
  ) {
    skill.ensureForms();
    final form = skill.forme[formIndex];
    final canDelete = skill.forme.length > 1;
    final formTitle = form.nome.trim().isEmpty
        ? 'Forma ${formIndex + 1}'
        : form.nome.trim();
    final masteryLimit = oculumSkillMasteryGrowthLimit(skill, formIndex);
    final masteryReached =
        form.usaOculumConfigurabile &&
        form.oculumMassimoUtilizzabile >= masteryLimit;
    final summary = [
      if (form.tipo.trim().isNotEmpty) form.tipo.trim(),
      if (form.costo.trim().isNotEmpty) form.costo.trim(),
      if (form.cooldown.trim().isNotEmpty) 'CD ${form.cooldown.trim()}',
      if (form.buff.trim().isNotEmpty) '@',
    ].join(' - ');

    return abilityColorFrame(
      cost: form.costo,
      benefitText: form.buff,
      effects: form.effettiStrutturati,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.only(bottom: 8),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: sheetExpansionKey('free_skill_${skillIndex}_form_$formIndex'),
          initiallyExpanded: false,
          maintainState: true,
          tilePadding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
          childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: tertiaryColor.withValues(alpha: 0.16),
            child: Text(
              '${formIndex + 1}',
              style: TextStyle(
                color: tertiaryColor,
                fontWeight: FontWeight.w900,
                fontSize: 12,
              ),
            ),
          ),
          title: Text(
            cleanUiText(
              '$formTitle '
              '(${form.oculumMinimoUtilizzabile}/'
              '${form.oculumMassimoUtilizzabile})',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: abilityBenefitColor(
                form.effettiStrutturati,
                fallback: form.buff,
              ),
            ),
          ),
          subtitle: summary.isEmpty
              ? null
              : Text(
                  cleanUiText(summary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                ),
          trailing: canDelete
              ? IconButton(
                  tooltip: t('Elimina forma', 'Delete form'),
                  onPressed: () => confermaEliminaFormaSkill(skill, formIndex),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                )
              : null,
          children: [
            smallInfoText(
              t(
                'Skill: capacità utilizzabile dal personaggio. Può avere costi, utilizzi, danni, cure, modificatori ed effetti. La modalità guidata è facoltativa: i vecchi testi restano validi.',
                'Skill: an ability used by the character. It may have costs, uses, damage, healing, modifiers and effects. Guided mode is optional: old text remains valid.',
              ),
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 8),
            skillFormTextField(
              skill: skill,
              form: form,
              formIndex: formIndex,
              label: t('Nome forma', 'Form name'),
              value: form.nome,
              onChanged: (value) => form.nome = value,
            ),
            titleCombatRoleEditor(oculumAbilityPlacement(form.tipo), (role) {
              form.tipo = oculumAbilityTypeWithPlacement(form.tipo, role);
              syncSkillLegacyFromForm(skill, formIndex);
            }),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Attivazione come Azione gratuita'),
              subtitle: const Text(
                'La Skill non consuma Azione o Reazione nella turnistica. Costi, requisiti e ricarica restano attivi.',
              ),
              value: form.azioneGratuita,
              onChanged: (value) {
                setState(() => form.azioneGratuita = value);
                programmaSalvataggio();
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Tipo / elemento', 'Type / element'),
                    value: form.tipo,
                    onChanged: (value) => form.tipo = value,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Livello / requisito', 'Level / requirement'),
                    value: form.livello,
                    onChanged: (value) => form.livello = value,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: ValueKey(
                'skill-cost-resource-$skillIndex-$formIndex-${form.costoStrutturato?.resource ?? 'text'}',
              ),
              isExpanded: true,
              initialValue: form.costoStrutturato == null
                  ? 'text'
                  : form.costoStrutturato!.resource.startsWith('item:')
                  ? 'item'
                  : form.costoStrutturato!.resource.startsWith('material:')
                  ? 'material'
                  : oculumEffectConsumableResourceKeys.contains(
                      form.costoStrutturato!.resource,
                    )
                  ? form.costoStrutturato!.resource
                  : 'text',
              decoration: fieldDecoration(
                t('Risorsa del costo', 'Cost resource'),
              ),
              items: [
                DropdownMenuItem(
                  value: 'text',
                  child: Text(t('Scrittura libera', 'Free text')),
                ),
                for (final resource
                    in oculumEffectConsumableResourceKeys.toSet())
                  DropdownMenuItem(
                    value: resource,
                    child: Text(structuredEffectResourceLabel(resource)),
                  ),
                DropdownMenuItem(
                  value: 'item',
                  child: Text(t('Oggetto dell’inventario', 'Inventory item')),
                ),
                DropdownMenuItem(
                  value: 'material',
                  child: Text(
                    t('Materiale dell’inventario', 'Inventory material'),
                  ),
                ),
              ],
              onChanged: (resource) {
                if (resource == null) return;
                setState(() {
                  if (resource == 'text') {
                    form.costoStrutturato = null;
                  } else {
                    final none = resource == 'nessuna';
                    final minimum = none
                        ? 0
                        : max(1, form.oculumMinimoUtilizzabile);
                    final maximum = none
                        ? 0
                        : max(minimum, form.oculumMassimoUtilizzabile);
                    final key = const {'item', 'material'}.contains(resource)
                        ? '$resource:'
                        : resource;
                    form.costoStrutturato = OculumSkillCost(
                      resource: key,
                      minimum: minimum,
                      maximum: maximum,
                      amountExpression: '$minimum',
                      variable: minimum != maximum,
                      additionalCosts: form.costoStrutturato?.additionalCosts,
                    );
                    form.costo = key;
                    form.oculumMinimoUtilizzabile = minimum;
                    form.oculumMassimoUtilizzabile = maximum;
                    form.oculumMassimoMaestriaIniziale = maximum;
                    form.oculumLimitiConfiguratiManualmente = true;
                  }
                  syncSkillLegacyFromForm(skill, formIndex);
                });
                programmaSalvataggio();
              },
            ),
            if (form.costoStrutturato?.resource.startsWith('item:') == true ||
                form.costoStrutturato?.resource.startsWith('material:') ==
                    true) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey(
                  'skill-cost-inventory-$skillIndex-$formIndex-${form.costoStrutturato!.resource}',
                ),
                isExpanded: true,
                initialValue: null,
                decoration:
                    fieldDecoration(
                      t(
                        'Scegli dal tuo inventario',
                        'Choose from your inventory',
                      ),
                    ).copyWith(
                      helperText:
                          '${t('Selezionato', 'Selected')}: ${form.costoStrutturato!.resource.split(':').skip(1).join(':')}',
                    ),
                items: [
                  for (final name
                      in inventario
                          .where((i) => i.quantita > 0)
                          .map((i) => i.nome)
                          .toSet())
                    DropdownMenuItem(
                      value: name,
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (name) {
                  if (name == null) return;
                  setState(() {
                    final prefix = form.costoStrutturato!.resource
                        .split(':')
                        .first;
                    final key =
                        '$prefix:${oculumNormalizeText(name).replaceAll(' ', '')}';
                    form.costoStrutturato!.resource = key;
                    form.costo = key;
                    syncSkillLegacyFromForm(skill, formIndex);
                  });
                  programmaSalvataggio();
                },
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Costo', 'Cost'),
                    value: form.costo,
                    onChanged: (value) {
                      oculumSetCharacterSkillCostText(form, value);
                      scheduleInputUiRefresh();
                    },
                    helper: t(
                      'Risorsa: Oculum, Resilienza, Materia, Obser, Volontà oppure Oggetto: nome. Imposta sotto Minimo e Massimo.',
                      'Resource: Oculum, Resilience, Matter, Obser, Will, or Item: name. Set Minimum and Maximum below.',
                    ),
                    showCommandHelp: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: 'Cooldown',
                    value: form.cooldown,
                    onChanged: (value) => form.cooldown = value,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Minimo utilizzabile', 'Minimum usable'),
                    value: '${form.oculumMinimoUtilizzabile}',
                    onChanged: (value) {
                      form.oculumMinimoUtilizzabile = max(
                        0,
                        readIntValue(value),
                      );
                      form.oculumLimitiConfiguratiManualmente = true;
                    },
                    enableCommandAutocomplete: false,
                    keyboardType: TextInputType.number,
                    inputFormatters: oculumNonNegativeIntegerFormatters,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Massimo utilizzabile', 'Maximum usable'),
                    value: '${form.oculumMassimoUtilizzabile}',
                    onChanged: (value) {
                      final parsed = max(0, readIntValue(value));
                      form.oculumMassimoUtilizzabile = parsed;
                      form.oculumMassimoMaestriaIniziale = parsed;
                      form.oculumLimitiConfiguratiManualmente = true;
                    },
                    enableCommandAutocomplete: false,
                    keyboardType: TextInputType.number,
                    inputFormatters: oculumNonNegativeIntegerFormatters,
                  ),
                ),
              ],
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: !form.oculumLimitiConfiguratiManualmente,
              title: Text(t('Costo dal testo', 'Cost from text')),
              subtitle: const Text(
                'Esempi: Materia 1, 1 Materia, @mat-1; oppure Obser 2/5. I limiti sono validi per la risorsa scelta.',
              ),
              onChanged: (value) {
                setState(() {
                  form.oculumLimitiConfiguratiManualmente = !value;
                  if (value) form.aggiornaLimitiOculumDaDescrizione();
                  syncSkillLegacyFromForm(skill, formIndex);
                });
                programmaSalvataggio(invalidateCaches: false);
              },
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: form.aumentoMassimoOculumAttivo,
              title: Text(t('Aumento massimo Oculum', 'Oculum maximum growth')),
              subtitle: Text(
                form.aumentoMassimoOculumAttivo
                    ? t(
                        'Attivo: usare la Skill può aumentare il massimo fino alla forma successiva.',
                        'Enabled: using the Skill can increase its maximum up to the next form.',
                      )
                    : t(
                        'Bloccato: la Skill consuma normalmente, ma il massimo non aumenta.',
                        'Locked: the Skill spends normally, but its maximum does not grow.',
                      ),
              ),
              secondary: Icon(
                form.aumentoMassimoOculumAttivo
                    ? Icons.trending_up
                    : Icons.lock_outline,
                color: form.aumentoMassimoOculumAttivo
                    ? tertiaryColor
                    : Colors.orangeAccent,
              ),
              onChanged: (value) {
                setState(() {
                  form.aumentoMassimoOculumAttivo = value;
                  syncSkillLegacyFromForm(skill, formIndex);
                });
                recordSkillFormOculumProgress(skillIndex, formIndex);
                programmaSalvataggio(invalidateCaches: false);
              },
            ),
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Usare questa skill aumenta il suo Oculum massimo: +1 utilizzando una quantità inferiore al massimo attuale, oppure +2 utilizzando esattamente il massimo. La crescita si ferma al massimale della Forma successiva; se questo non è definito, può aumentare al massimo di 10.',
                'Using this skill increases its maximum Oculum: +1 when using less than the current maximum, or +2 when using exactly the maximum. Growth stops at the next Form maximum; if it is not defined, it can increase by at most 10.',
              ),
              color: Colors.grey.shade300,
            ),
            if (masteryReached) ...[
              const SizedBox(height: 6),
              Text(
                t('Massimale di Maestria raggiunto', 'Mastery maximum reached'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
            const SizedBox(height: 8),
            skillFormTextField(
              skill: skill,
              form: form,
              formIndex: formIndex,
              label: t('Descrizione', 'Description'),
              value: form.descrizione,
              maxLines: 4,
              onChanged: (value) {
                form.descrizione = value;
                if (form.aggiornaLimitiOculumDaDescrizione()) {
                  scheduleInputUiRefresh();
                }
              },
              helper: t(
                'Spiega narrativamente cosa fa. Esempio: il bersaglio viene immobilizzato dal ghiaccio.',
                'Describe what it does. Example: the target is immobilized by ice.',
              ),
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            skillFormTextField(
              skill: skill,
              form: form,
              formIndex: formIndex,
              label: t('Effetto', 'Effect'),
              value: form.effetto,
              maxLines: 3,
              onChanged: (value) => form.effetto = value,
              helper: t(
                'Effetto mostrato durante l’uso. Esempio: @Danni+3',
                'Effect shown during use. Example: @Danni+3',
              ),
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            skillFormTextField(
              skill: skill,
              form: form,
              formIndex: formIndex,
              label: t('Buff / comando @', '@ buff / command'),
              value: form.buff,
              maxLines: 2,
              onChanged: (value) => form.buff = value,
              helper: t(
                'Modifica automaticamente statistiche e condizioni. Esempio: @Difesa+2',
                'Automatically changes stats and conditions. Example: @Difesa+2',
              ),
              showCommandHelp: true,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Danni', 'Damage'),
                    value: form.danni,
                    onChanged: (value) => form.danni = value,
                    helper: '@Danni+3',
                    showCommandHelp: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Cura', 'Healing'),
                    value: form.cura,
                    onChanged: (value) => form.cura = value,
                    helper: '@HP+5',
                    showCommandHelp: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: skillFormTextField(
                    skill: skill,
                    form: form,
                    formIndex: formIndex,
                    label: t('Difesa', 'Defense'),
                    value: form.difesa,
                    onChanged: (value) => form.difesa = value,
                    helper: '@Difesa+2',
                    showCommandHelp: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            skillFormTextField(
              skill: skill,
              form: form,
              formIndex: formIndex,
              label: t('Note', 'Notes'),
              value: form.note,
              maxLines: 3,
              onChanged: (value) => form.note = value,
            ),
            progressionRequirementsEditor(
              form.unlockRequirements,
              storageId: 'skill_${skillIndex}_$formIndex',
            ),
            structuredCostEditor(
              cost: form.costoStrutturato,
              storageId: 'skill_${skillIndex}_form_$formIndex',
              onChanged: (value) {
                setState(() {
                  form.costoStrutturato = value;
                  if (value != null) {
                    form.oculumMinimoUtilizzabile = value.minimum;
                    form.oculumMassimoUtilizzabile = value.maximum;
                    form.oculumMassimoMaestriaIniziale = value.maximum;
                    form.oculumLimitiConfiguratiManualmente = true;
                    form.costo = value.resource;
                    syncSkillLegacyFromForm(skill, formIndex);
                  }
                });
              },
            ),
            structuredCooldownEditor(
              cooldown: form.cooldownStrutturato,
              storageId: 'skill_${skillIndex}_form_$formIndex',
              onChanged: (value) {
                setState(() => form.cooldownStrutturato = value);
              },
            ),
            structuredEffectsEditor(
              effects: form.effettiStrutturati,
              previousEffects: formIndex > 0
                  ? skill.forme[formIndex - 1].effettiStrutturati
                  : null,
              freeText: <String>[
                form.descrizione,
                form.effetto,
                form.buff,
                form.danni,
                form.cura,
                form.difesa,
              ].where((value) => value.trim().isNotEmpty).join(' e '),
              storageId: 'skill_${skillIndex}_form_$formIndex',
              onChanged: () {
                syncSkillLegacyFromForm(skill, formIndex);
                invalidateDerivedDataCaches();
              },
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed:
                    readIntValue(
                          form.unlockRequirements[oculumTheftUsesRequirement],
                        ) >
                        oculumTheftUses
                    ? null
                    : () => unawaited(
                        usaFormaSkill(skill, skillIndex, formIndex),
                      ),
                icon: const Icon(Icons.play_arrow),
                label: Text(t('Usa forma', 'Use form')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget skillFormsEditor(CharacterSkill skill, int skillIndex) {
    skill.ensureForms();
    const maxSkillForms = 12;
    final canAdd = !skill.nonEvolvibile && skill.forme.length < maxSkillForms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.account_tree, color: tertiaryColor, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t('Forme Skill', 'Skill Forms'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              skill.nonEvolvibile
                  ? 'Non evolvibile'
                  : '${skill.forme.length}/$maxSkillForms',
              style: TextStyle(
                color: canAdd ? tertiaryColor : Colors.grey.shade400,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        smallInfoText(
          t(
            'Le Skill vecchie sono Forma 1. Se la Skill e equipaggiata, i comandi @ nelle forme contano una sola volta.',
            'Old Skills are Form 1. If the Skill is equipped, @ commands inside forms count once.',
          ),
          color: Colors.grey.shade300,
        ),
        const SizedBox(height: 10),
        if (skill.scrollData['passiveId'] == oculumRhinoStoneguardPassiveId)
          campoModello(
            label: t(
              'Scudo normale a inizio Fight (% Vita massima)',
              'Normal Shield at Fight start (% maximum Life)',
            ),
            initialValue:
                '${readIntValue(skill.scrollData['startingShieldPercent'], fallback: oculumRhinoStoneguardShieldPercent)}',
            onChanged: (value) {
              skill.scrollData['startingShieldPercent'] = max(
                0,
                readIntValue(value),
              );
              programmaSalvataggio();
            },
          ),
        if (skill.scrollData['kind'] == 'corruption') ...[
          campoModello(
            label: t(
              'Resistenza Corruzione aggiuntiva (%)',
              'Additional Corruption resistance (%)',
            ),
            initialValue: '${oculumCorruptionMasteryBonus([skill])}',
            onChanged: (value) {
              skill.scrollData['resistancePercent'] = max(
                0,
                readIntValue(value),
              );
              programmaSalvataggio();
            },
          ),
          smallInfoText(
            t(
              'Si somma alla resistenza già presente: 20% + 50% = 70%.',
              'Adds to existing resistance: 20% + 50% = 70%.',
            ),
          ),
          campoModello(
            label: t(
              'Controllo bersagli Corruzione (%)',
              'Corruption target control (%)',
            ),
            initialValue:
                '${readIntValue(skill.scrollData['targetControlPercent'], fallback: 90)}',
            onChanged: (value) {
              skill.scrollData['targetControlPercent'] = readIntValue(
                value,
              ).clamp(0, 100);
              programmaSalvataggio();
            },
          ),
          campoModello(
            label: t(
              'Ricarica Corruzione (turni)',
              'Corruption cooldown (turns)',
            ),
            initialValue: '${corruptionSkillCooldown(skill).amount}',
            onChanged: (value) {
              final amount = max(0, readIntValue(value));
              skill.scrollData['cooldownTurns'] = amount;
              corruptionSkillCooldown(skill).amount = amount;
              programmaSalvataggio();
            },
          ),
          const SizedBox(height: 10),
        ],
        for (int formIndex = 0; formIndex < skill.forme.length; formIndex++)
          skillFormEditorTile(skill, skillIndex, formIndex),
        if (canAdd)
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                skill.forme.add(
                  CharacterSkillForm(nome: 'Forma ${skill.forme.length + 1}'),
                );
                skill.ensureForms();
                risultato = t('Forma aggiunta.', 'Form added.');
                aggiungiLog(risultato);
              });
              programmaSalvataggio();
            },
            icon: const Icon(Icons.add),
            label: Text(t('Aggiungi forma', 'Add form')),
          ),
      ],
    );
  }

  bool isWrittenOpenSkill(CharacterSkill skill) => const {
    'open',
    'open skill',
    'skill open',
    'open mostro',
    'monster open',
  }.contains(oculumAbilityTypeWithPlacement(skill.tipo, '').toLowerCase());

  Widget freeSkillsPanel({bool onlyOpens = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!onlyOpens) ...[
          sectionTitle(t('Skill Scritte', 'Written Skills')),
          stat35ChoicePanel(),
          creationSkillLearningPanel(),
          gothicPanel(
            borderColor: tertiaryColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Crea Skill Libera', 'Create Free Skill'),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                smallInfoText(
                  t(
                    'Skill libere, tecniche, talenti, cerchi e poteri ottenuti da Titoli, oggetti o storia. Possono anche aggiungere stats, danni e difesa.',
                    'Free skills, techniques, talents, circles and powers gained from Titles, items or story. They can also add stats, damage and defense.',
                  ),
                ),
                const SizedBox(height: 12),
                campoTesto(
                  label: t('Nome Skill', 'Skill Name'),
                  controller: skillNomeController,
                  numero: false,
                ),
                const SizedBox(height: 12),
                campoTesto(
                  label: t('Tipo Skill', 'Skill Type'),
                  controller: skillTipoController,
                  numero: false,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: campoTesto(
                        label: t('Costo', 'Cost'),
                        controller: skillCostoController,
                        numero: false,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: campoTesto(
                        label: 'Cooldown',
                        controller: skillCooldownController,
                        numero: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                campoTesto(
                  label: t('Descrizione Skill', 'Skill Description'),
                  controller: skillDescrizioneController,
                  numero: false,
                  maxLines: 5,
                ),
                const SizedBox(height: 12),
                skillBonusCreateFields(),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: creaSkill,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tertiaryColor,
                    foregroundColor: tertiaryColor.computeLuminance() > 0.45
                        ? Colors.black
                        : Colors.white,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: Text(t('Crea Skill', 'Create Skill')),
                ),
                if (haPermessiMaster)
                  OutlinedButton.icon(
                    onPressed: () =>
                        showAbilityCatalogue(masterAssignment: true),
                    icon: const Icon(Icons.library_add_outlined),
                    label: Text(t('Assegna Skill', 'Assign Skill')),
                  ),
              ],
            ),
          ),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 2 : 1;
            const gap = 8.0;
            final itemWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final i in Iterable<int>.generate(
                  skills.length,
                ).where((i) => isWrittenOpenSkill(skills[i]) == onlyOpens))
                  SizedBox(
                    width: itemWidth,
                    child: functionAnchor(
                      'free_skill_$i',
                      abilityColorFrame(
                        cost: skills[i].forme
                            .map((form) => form.costo)
                            .join(' '),
                        effects: skills[i].forme.expand(
                          (form) => form.effettiStrutturati,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  onPressed: () {
                                    if (skills[i].passiva) return;
                                    setState(() {
                                      final quickRes =
                                          skillQuickResilienzaBonus(skills[i]);
                                      final nuovaEquipaggiata =
                                          !skills[i].equipaggiata;
                                      skills[i].equipaggiata =
                                          nuovaEquipaggiata;
                                      if (!nuovaEquipaggiata) {
                                        removeActiveStructuredEffectsForSourcePrefix(
                                          skills[i].nome,
                                        );
                                      }
                                      final segno = nuovaEquipaggiata ? 1 : -1;
                                      applicaBonusSkillAttuali(
                                        skills[i],
                                        segno,
                                      );
                                      rimarginaHpDaAumentoResilienza(
                                        quickRes * segno,
                                      );
                                      aggiungiLog(
                                        '${skills[i].nome}: ${skills[i].equipaggiata ? "equipaggiata" : "rimossa"}.',
                                      );
                                    });
                                    if (skills[i].equipaggiata) {
                                      applyEffectCommandsFromText(
                                        skills[i].toJson().toString(),
                                        source: skills[i].nome,
                                      );
                                    } else {
                                      removeConditionsFromSource(
                                        skills[i].nome,
                                      );
                                    }
                                    programmaSalvataggio();
                                  },
                                  icon: Icon(
                                    skills[i].equipaggiata
                                        ? Icons.check_circle
                                        : Icons.radio_button_unchecked,
                                    color: skills[i].equipaggiata
                                        ? tertiaryColor
                                        : Colors.grey,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    skills[i].equipaggiata
                                        ? t(
                                            'Skill equipaggiata',
                                            'Equipped skill',
                                          )
                                        : t(
                                            'Skill non equipaggiata',
                                            'Unequipped skill',
                                          ),
                                    style: TextStyle(
                                      color: skills[i].equipaggiata
                                          ? tertiaryColor
                                          : Colors.grey,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: t(
                                    'Copia / invia Skill',
                                    'Copy / send Skill',
                                  ),
                                  onPressed: () =>
                                      mostraDialogCopiaSkill(skills[i]),
                                  icon: Icon(Icons.send, color: primaryColor),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      if (skills[i].equipaggiata) {
                                        applicaBonusSkillAttuali(skills[i], -1);
                                        rimarginaHpDaAumentoResilienza(
                                          -skillQuickResilienzaBonus(skills[i]),
                                        );
                                      }
                                      removeActiveStructuredEffectsForSourcePrefix(
                                        skills[i].nome,
                                      );
                                      aggiungiLog(
                                        'Skill eliminata: ${skills[i].nome}.',
                                      );
                                      skills.removeAt(i);
                                    });
                                    programmaSalvataggio();
                                  },
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            campoModello(
                              label: t('Nome Skill', 'Skill Name'),
                              initialValue: skills[i].nome,
                              onChanged: (value) => skills[i].nome = value,
                            ),
                            const SizedBox(height: 8),
                            combatPlacementTypeEditor(
                              label: t('Tipo Skill', 'Skill Type'),
                              initialValue: skills[i].tipo,
                              onChanged: (value) {
                                skills[i].tipo = value;
                                skills[i].ensureForms();
                                skills[i].forme.first.tipo = value;
                              },
                            ),
                            const SizedBox(height: 10),
                            skillFormsEditor(skills[i], i),
                            const SizedBox(height: 10),
                            skillBonusEditFields(skills[i]),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // =====================================================
  // TITOLI
  // =====================================================

  String titleEditorAnchorId(
    OculumTitle titolo, {
    bool trattoRazziale = false,
  }) {
    final list = trattoRazziale ? trattiRazziali : titoli;
    final index = list.indexWhere((item) => identical(item, titolo));
    if (index < 0) return 'titles_root';
    return trattoRazziale
        ? 'racial_trait_editor_$index'
        : 'title_editor_$index';
  }

  Widget plusEyeButton({
    required String label,
    required Color color,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 104,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.85),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CustomPaint(
                size: const Size(58, 34),
                painter: SmallPlusEyePainter(
                  primaryColor: primaryColor,
                  secondaryColor: color,
                  tertiaryColor: tertiaryColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 10),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget conditionalBuffPanel({
    required String title,
    required List<ConditionalBuffEntry> buffs,
    required Color color,
    bool appliesToCurrentStats = true,
  }) {
    return gothicPanel(
      borderColor: color.withValues(alpha: 0.75),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Buff che si attivano solo quando una condizione è vera. Esempio: “di notte”, “contro demoni”, “quando l’Open è attiva”.',
              'Buffs that activate only when a condition is true. Example: “at night”, “against demons”, “when the Open is active”.',
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                buffs.add(
                  ConditionalBuffEntry(
                    nome: t('Nuovo Buff Condizionale', 'New Conditional Buff'),
                    descrizione: '',
                    condizione: '',
                  ),
                );
              });

              programmaSalvataggio();
            },
            icon: const Icon(Icons.add),
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              foregroundColor: color.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
            label: Text(
              t('Aggiungi Buff Condizionale', 'Add Conditional Buff'),
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < buffs.length; i++)
            gothicPanel(
              borderColor: buffs[i].attivo
                  ? tertiaryColor
                  : primaryColor.withValues(alpha: 0.55),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    value: buffs[i].attivo,
                    title: Text(
                      buffs[i].attivo
                          ? t('Buff attivo', 'Buff active')
                          : t('Buff spento', 'Buff inactive'),
                      style: TextStyle(
                        color: buffs[i].attivo ? tertiaryColor : Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      t(
                        'Quando è attivo, i bonus entrano nelle statistiche totali.',
                        'When active, bonuses are added to total stats.',
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        final deltaRes = appliesToCurrentStats
                            ? buffs[i].resilienza * (value ? 1 : -1)
                            : 0;
                        buffs[i].attivo = value;
                        rimarginaHpDaAumentoResilienza(deltaRes);
                      });

                      programmaSalvataggio();
                    },
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Nome Buff', 'Buff Name'),
                    initialValue: buffs[i].nome,
                    onChanged: (value) => buffs[i].nome = value,
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Condizione', 'Condition'),
                    initialValue: buffs[i].condizione,
                    onChanged: (value) => buffs[i].condizione = value,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Descrizione', 'Description'),
                    initialValue: buffs[i].descrizione,
                    onChanged: (value) => buffs[i].descrizione = value,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: campoModello(
                          label: '+ Res',
                          initialValue: buffs[i].resilienza.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            final deltaRes =
                                appliesToCurrentStats && buffs[i].attivo
                                ? nuovo - buffs[i].resilienza
                                : 0;
                            buffs[i].resilienza = nuovo;
                            rimarginaHpDaAumentoResilienza(deltaRes);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: campoModello(
                          label: '+ Vol',
                          initialValue: buffs[i].volonta.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            buffs[i].volonta = nuovo;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: campoModello(
                          label: '+ Mat',
                          initialValue: buffs[i].materia.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            buffs[i].materia = nuovo;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: campoModello(
                          label: '+ Ocu',
                          initialValue: buffs[i].oculum.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            buffs[i].oculum = nuovo;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: 'Karma',
                    initialValue: buffs[i].karma.toString(),
                    onChanged: (value) {
                      buffs[i].karma = int.tryParse(value.trim()) ?? 0;
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: () {
                        setState(() {
                          final deltaRes =
                              appliesToCurrentStats && buffs[i].attivo
                              ? -buffs[i].resilienza
                              : 0;
                          buffs.removeAt(i);
                          rimarginaHpDaAumentoResilienza(deltaRes);
                        });

                        programmaSalvataggio();
                      },
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget karmaTitleEditorRow({
    required int value,
    required void Function(int) onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () => onChanged(-1),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7A1026),
              foregroundColor: Colors.white,
            ),
            child: const Text('-1'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton(
            onPressed: () => onChanged(0),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('0'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton(
            onPressed: () => onChanged(1),
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
            ),
            child: const Text('+1'),
          ),
        ),
      ],
    );
  }

  // Only the confirmed draft reaches the sheet. In particular a preview must
  // neither create a Skill Open nor activate a Title or claim Open experience.
  Future<TitleExtraSkillEntry?> _editGrantedSkill(
    TitleExtraSkillEntry source, {
    required String heading,
    required bool named,
    required bool activation,
    required bool adding,
    required String extraText,
  }) {
    final draft = TitleExtraSkillEntry.fromJson(
      jsonDecode(jsonEncode(source.toJson())) as Map<String, dynamic>,
    );
    final before = jsonEncode(draft.toJson());
    const storageId = 'title_skill_draft';
    final roles = {
      '': t('Automatico', 'Automatic'),
      'attacco': t('Attacco', 'Attack'),
      'difesa': t('Difesa', 'Defense'),
      'supporto': t('Utility e supporto', 'Utility and support'),
    };
    return showDialog<TitleExtraSkillEntry>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) {
          final cost = draft.cost;
          // The legacy parser normalizes an empty item name to "nessuna".
          // An unfinished inventory input must not silently become free.
          final costValid = cost == null ||
              cost.isValid(subtraits: hiddenEyeStats) &&
                  [cost, ...cost.additionalCosts].every((part) {
                    final key = part.resource;
                    if (!key.startsWith('item:') &&
                        !key.startsWith('material:')) {
                      return true;
                    }
                    return oculumNormalizeArtSkillCostResource(key) != 'nessuna';
                  });
          final changed = adding || jsonEncode(draft.toJson()) != before;
          return AlertDialog(
            key: const ValueKey('title_skill_editor'),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 16,
            ),
            titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            backgroundColor: backgroundMidColor,
            title: Text(heading),
            content: SizedBox(
              width: 580,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (named) ...[
                      const SizedBox(height: 8),
                      campoModello(
                        draftOnly: true,
                        fieldKey: const ValueKey('title_skill_name'),
                        label: t('Nome Skill', 'Skill name'),
                        initialValue: draft.nome,
                        onChanged: (value) => update(() => draft.nome = value),
                      ),
                    ],
                    const SizedBox(height: 12),
                    campoModello(
                      draftOnly: true,
                      fieldKey: const ValueKey('title_skill_description'),
                      label: activation
                          ? t('Descrizione Open', 'Open description')
                          : t('Descrizione Skill', 'Skill description'),
                      initialValue: draft.descrizione,
                      maxLines: 3,
                      showCommandHelp: true,
                      onChanged: (value) =>
                          update(() => draft.descrizione = value),
                    ),
                    const SizedBox(height: 12),
                    Text(t('Gruppo in combattimento', 'Combat group')),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final role in roles.entries)
                          ChoiceChip(
                            key: ValueKey('title_skill_role_${role.key}'),
                            selected: draft.combatRole == role.key,
                            label: Text(role.value),
                            onSelected: (_) =>
                                update(() => draft.combatRole = role.key),
                          ),
                      ],
                    ),
                    if (!roles.containsKey(draft.combatRole))
                      Text(
                        '${t('Gruppo salvato', 'Saved group')} · ${draft.combatRole}',
                      ),
                    if (!activation) ...[
                      structuredCostEditor(
                        draftState: update,
                        storageId: storageId,
                        cost: draft.cost,
                        onChanged: (cost) => update(() => draft.cost = cost),
                      ),
                      if (!costValid)
                        Text(
                          t(
                            'Controlla risorse, doppioni e intervalli dei costi.',
                            'Check cost resources, duplicates and ranges.',
                          ),
                          style: const TextStyle(color: Colors.orangeAccent),
                        ),
                      structuredCooldownEditor(
                        draftState: update,
                        storageId: storageId,
                        cooldown: draft.cooldown,
                        onChanged: (cooldown) =>
                            update(() => draft.cooldown = cooldown),
                      ),
                    ],
                    structuredEffectsEditor(
                      draftState: update,
                      effects: draft.effects,
                      storageId: storageId,
                      freeText: [
                        draft.descrizione,
                        extraText,
                      ].where((value) => value.trim().isNotEmpty).join(' e '),
                      onChanged: () {},
                    ),
                    smallInfoText(
                      t(
                        'Apri un effetto per impostare bersagli, durata e condizioni disponibili.',
                        'Open an effect to set available targets, duration and conditions.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: Text(t('Annulla', 'Cancel')),
              ),
              FilledButton(
                key: const ValueKey('title_skill_save'),
                onPressed: changed && costValid
                    ? () => Navigator.pop(dialog, draft)
                    : null,
                child: Text(t('Salva', 'Save')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget titleCard(
    OculumTitle titolo,
    int index, {
    bool trattoRazziale = false,
  }) {
    final equipped = titolo.equipaggiato;
    final openExtraCount = titolo.openExtra.length;
    final list = trattoRazziale ? trattiRazziali : titoli;
    final titleKind = trattoRazziale
        ? t('Tratto razziale', 'Racial trait')
        : t('Titolo', 'Title');
    final sectionId =
        '${trattoRazziale ? 'racial_trait' : 'title'}_${currentSheetScrollId()}_$index';
    final expanded = _expandedFunctionSections.contains(sectionId);
    final categoryColor = trattoRazziale
        ? const Color(0xFF7EE7C8)
        : titleCategoryColor(normalizeTitleCategory(titolo.tipo));
    final borderColor = titolo.openAttiva
        ? tertiaryColor
        : equipped
        ? categoryColor
        : categoryColor.withValues(alpha: 0.55);
    final titleColor = titolo.openAttiva
        ? tertiaryColor
        : equipped
        ? categoryColor
        : Colors.white;
    final quickBonuses = titleQuickBonuses(titolo);
    final titleSubtitleParts = <String>[
      if (titolo.tipo.trim().isNotEmpty) cleanUiText(titolo.tipo),
      if (titolo.sempreVisibile) 'SEMPRE VISIBILE',
      if (titolo.openAttiva) t('Open attiva', 'Open active'),
      if (quickBonuses.isNotEmpty)
        '${quickBonuses.length} ${t('comandi @', '@ commands')}',
    ];

    Widget skillButton(
      String slot,
      String heading, {
      required TitleExtraSkillEntry Function() read,
      ValueChanged<TitleExtraSkillEntry>? apply,
      bool named = true,
      bool activation = false,
      String Function()? extraText,
    }) {
      final adding = apply == null;
      return OutlinedButton.icon(
        key: ValueKey('title_skill_edit_$slot'),
        icon: Icon(adding ? Icons.add : Icons.tune),
        label: Text(heading),
        onPressed: () async {
          // The first autosave can assign a sheetTag while this dialog is open.
          // The selected index and original title identity survive that save.
          final origin = schedaCorrente;
          final source = read();
          final draft = await _editGrantedSkill(
            source,
            heading: heading,
            named: named,
            activation: activation,
            adding: adding,
            extraText: extraText?.call() ?? '',
          );
          if (draft == null ||
              !mounted ||
              schedaCorrente != origin ||
              !list.contains(titolo)) {
            return;
          }
          if (apply == null) {
            aggiungiSkillExtraTitolo(titolo, draft);
            return;
          }
          // A turn may have elapsed during editing. Keep the live cooldown
          // when its definition has not changed, including its encounter data.
          final live = source.cooldown;
          final edited = draft.cooldown;
          if (live != null &&
              edited != null &&
              live.amount == edited.amount &&
              live.unit == edited.unit &&
              live.startsReady == edited.startsReady &&
              live.initialRemaining == edited.initialRemaining) {
            draft.cooldown = live;
          }
          setState(() => apply(draft));
          programmaSalvataggio();
        },
      );
    }

    Widget openEditors([TitleOpenEntry? extra]) {
      final suffix = extra == null ? '' : '_${titolo.openExtra.indexOf(extra)}';
      TitleExtraSkillEntry? config() =>
          extra == null ? titolo.openSkillConfig : extra.openSkillConfig;
      String text() => extra?.openSkill ?? titolo.openSkill;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          skillButton(
            'open$suffix',
            t('Configura Skill Open', 'Configure Open Skill'),
            read: () {
              final saved = config();
              if (saved == null) {
                return TitleExtraSkillEntry(descrizione: text());
              }
              // A previous client may have edited just the legacy description.
              if (text().isEmpty || saved.descrizione == text()) return saved;
              return TitleExtraSkillEntry.fromJson(saved.toJson())
                ..descrizione = text()
                ..cooldown = saved.cooldown;
            },
            apply: (draft) {
              if (extra == null) {
                titolo.openSkillConfig = draft;
                titolo.openSkill = draft.descrizione;
              } else {
                extra.openSkillConfig = draft;
                extra.openSkill = draft.descrizione;
              }
            },
          ),
          skillButton(
            'activation$suffix',
            t('Configura attivazione Open', 'Configure Open activation'),
            named: false,
            activation: true,
            read: () => TitleExtraSkillEntry(
              descrizione: extra?.descrizione ?? titolo.openDescription,
              combatRole: extra?.combatRole ?? titolo.openCombatRole,
              effects: extra?.effects ?? titolo.openEffects,
            ),
            extraText: () => extra?.openBuff ?? titolo.openBuff,
            apply: (draft) {
              if (extra == null) {
                titolo.openDescription = draft.descrizione;
                titolo.openCombatRole = draft.combatRole;
                titolo.openEffects = draft.effects;
              } else {
                extra.descrizione = draft.descrizione;
                extra.combatRole = draft.combatRole;
                extra.effects = draft.effects;
              }
            },
          ),
        ],
      );
    }

    Widget titleSkill([TitleExtraSkillEntry? extra]) {
      final suffix = extra == null
          ? ''
          : '_${titolo.skillExtra.indexOf(extra)}';
      return skillButton(
        'base$suffix',
        t('Configura Skill del Titolo', 'Configure Title Skill'),
        named: extra != null,
        read: () =>
            extra ??
            TitleExtraSkillEntry(
              descrizione: titolo.skill,
              combatRole: titolo.skillCombatRole,
              effects: titolo.skillEffects,
              cost: titolo.skillCost,
              cooldown: titolo.skillCooldown,
            ),
        apply: (draft) {
          if (extra == null) {
            titolo.skill = draft.descrizione;
            titolo.skillCombatRole = draft.combatRole;
            titolo.skillEffects = draft.effects;
            titolo.skillCost = draft.cost;
            titolo.skillCooldown = draft.cooldown;
          } else {
            final current = titolo.skillExtra.indexOf(extra);
            if (current >= 0) titolo.skillExtra[current] = draft;
          }
        },
      );
    }

    void toggleTitleEquipped() {
      if (!trattoRazziale) {
        final pool = titleSlotPool(titolo);
        if (titolo.equipaggiato &&
            pool == 'Titolo Malanno' &&
            !haPermessiMaster) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Un Titolo Malanno non si rimuove volontariamente: va curato con il Master.',
              ),
            ),
          );
          return;
        }
        if (!titolo.equipaggiato && !ensureTitleSlotAvailable(titolo)) {
          return;
        }
      }
      setState(() {
        final runtimeRes =
            titleQuickResilienzaBonus(titolo) +
            buffCondizionaleResilienza(titolo);
        titolo.equipaggiato = !titolo.equipaggiato;
        if (!titolo.equipaggiato) titolo.equippedSlotPool = '';
        final segno = titolo.equipaggiato ? 1 : -1;
        applicaBonusTitoloAttuali(titolo, segno);
        rimarginaHpDaAumentoResilienza(runtimeRes * segno);
        if (!titolo.equipaggiato) {
          titolo.openAttiva = false;
          for (final open in titolo.openExtra) {
            open.attiva = false;
          }
        }
        oculumNormalizeAlwaysVisibleTitles([
          ...titoli,
          ...trattiRazziali,
        ], racialTraits: trattiRazziali);
        aggiungiLog(
          '${titolo.equipaggiato ? "Equipaggiato" : "Rimosso"} $titleKind: [${titolo.nome}].',
        );
      });
      if (titolo.equipaggiato) {
        applyEffectCommandsFromText(
          titolo.toJson().toString(),
          source: titolo.nome,
        );
      } else {
        removeConditionsFromSource(titolo.nome);
      }
      syncMasterInitiativeVisibleTitle(schedaCorrente);
      programmaSalvataggio();
    }

    void deleteTitle() {
      final currentIndex = list.indexOf(titolo);
      if (currentIndex < 0) return;
      setState(() {
        _expandedFunctionSections.remove(sectionId);
        if (titolo.equipaggiato) {
          applicaBonusTitoloAttuali(titolo, -1);
          rimarginaHpDaAumentoResilienza(
            -titleQuickResilienzaBonus(titolo) -
                buffCondizionaleResilienza(titolo),
          );
        }
        aggiungiLog('$titleKind eliminato: [${titolo.nome}].');
        list.removeAt(currentIndex);
        oculumNormalizeAlwaysVisibleTitles([
          ...titoli,
          ...trattiRazziali,
        ], racialTraits: trattiRazziali);
      });
      programmaSalvataggio();
    }

    void duplicateTitle() {
      final currentIndex = list.indexOf(titolo);
      if (currentIndex < 0) return;
      if (trattoRazziale && list.length >= 13) {
        setState(() {
          risultato = t(
            'Puoi avere al massimo 13 Tratti razziali.',
            'You can have at most 13 Racial Traits.',
          );
        });
        return;
      }
      final copy = copiaTitolo(titolo)
        ..nome = '${titolo.nome} - ${t('copia', 'copy')}'
        ..equipaggiato = false
        ..openAttiva = false
        ..chiaveSistema = '';
      for (final open in copy.openExtra) {
        open.attiva = false;
      }
      setState(() {
        list.insert(currentIndex + 1, copy);
        aggiungiLog('$titleKind duplicato: [${titolo.nome}].');
      });
      programmaSalvataggio();
    }

    Future<void> showTitleContextMenu(Offset position) async {
      final choice = await showMenu<String>(
        context: context,
        color: const Color(0xFF10121A),
        position: RelativeRect.fromLTRB(
          position.dx,
          position.dy,
          position.dx,
          position.dy,
        ),
        items: <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            value: 'equip',
            child: ListTile(
              leading: Icon(
                titolo.equipaggiato
                    ? Icons.remove_circle_outline
                    : Icons.check_circle_outline,
              ),
              title: Text(
                titolo.equipaggiato
                    ? t('Rimuovi equipaggiamento', 'Unequip')
                    : t('Equipaggia', 'Equip'),
              ),
            ),
          ),
          PopupMenuItem<String>(
            value: 'send',
            child: ListTile(
              leading: const Icon(Icons.send_outlined),
              title: Text(t('Copia o invia', 'Copy or send')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'duplicate',
            enabled: !trattoRazziale || list.length < 13,
            child: ListTile(
              leading: const Icon(Icons.copy),
              title: Text(t('Duplica', 'Duplicate')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'manual',
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(t('Cerca nel manuale', 'Search in manual')),
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'delete',
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(t('Elimina', 'Delete')),
            ),
          ),
        ],
      );
      if (!mounted || choice == null || !list.contains(titolo)) return;
      switch (choice) {
        case 'equip':
          toggleTitleEquipped();
          break;
        case 'send':
          await mostraDialogCopiaTitolo(titolo);
          break;
        case 'duplicate':
          duplicateTitle();
          break;
        case 'manual':
          openManualForQuickTerm(titolo.nome);
          break;
        case 'delete':
          deleteTitle();
          break;
      }
    }

    final card = gothicPanel(
      borderColor: borderColor,
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: sheetExpansionKey(sectionId),
          initiallyExpanded: expanded,
          onExpansionChanged: (value) {
            if (!mounted) return;
            setState(() {
              if (value) {
                _expandedFunctionSections.add(sectionId);
              } else {
                _expandedFunctionSections.remove(sectionId);
              }
            });
          },
          tilePadding: const EdgeInsets.fromLTRB(10, 4, 8, 4),
          childrenPadding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          iconColor: borderColor,
          collapsedIconColor: borderColor,
          leading: Tooltip(
            message: equipped
                ? t('Rimuovi Titolo', 'Unequip Title')
                : t('Equipaggia Titolo', 'Equip Title'),
            child: IconButton(
              onPressed: toggleTitleEquipped,
              icon: Icon(
                equipped ? Icons.check_circle : Icons.radio_button_unchecked,
                color: equipped ? categoryColor : Colors.grey,
              ),
            ),
          ),
          title: Text(
            '[${titolo.nome}]',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: titleColor,
            ),
          ),
          subtitle: titleSubtitleParts.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    titleSubtitleParts.join(' - '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor.withValues(alpha: 0.78),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (titolo.chiaveSistema.isNotEmpty)
                Tooltip(
                  message: t(
                    'Creato automaticamente dal sistema delle Art.',
                    'Automatically created by the Art system.',
                  ),
                  child: Icon(Icons.auto_awesome, color: tertiaryColor),
                ),
              IconButton(
                tooltip: t('Copia / invia Titolo', 'Copy / send Title'),
                onPressed: () => mostraDialogCopiaTitolo(titolo),
                icon: Icon(Icons.send, color: primaryColor),
              ),
              IconButton(
                tooltip: t('Elimina Titolo', 'Delete Title'),
                onPressed: deleteTitle,
                icon: const Icon(Icons.delete, color: Colors.redAccent),
              ),
              Icon(Icons.expand_more, color: borderColor),
            ],
          ),
          children: expanded
              ? [
                  titleQuickCombatLine(titolo),
                  if (quickBonuses.isNotEmpty) const SizedBox(height: 8),
                  const SizedBox(height: 10),
                  campoModello(
                    label: t('Nome Titolo', 'Title Name'),
                    initialValue: titolo.nome,
                    onChanged: (value) {
                      titolo.nome = value;
                      if (titolo.sempreVisibile) {
                        syncMasterInitiativeVisibleTitle(schedaCorrente);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Tipo Titolo', 'Title Type'),
                    initialValue: titolo.tipo,
                    onChanged: (value) => titolo.tipo = value,
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Ottenimento', 'Obtained'),
                    initialValue: titolo.ottenimento,
                    onChanged: (value) => titolo.ottenimento = value,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Leggenda', 'Legend'),
                    initialValue: titolo.leggenda,
                    onChanged: (value) {
                      titolo.leggenda = value;
                      if (titolo.sempreVisibile) {
                        syncMasterInitiativeVisibleTitle(schedaCorrente);
                      }
                    },
                    maxLines: 5,
                    helper: t(
                      'Scrivi la storia, la memoria o la diceria legata a questo Titolo.',
                      'Write the story, memory, or tale connected to this Title.',
                    ),
                  ),
                  ...[
                    const SizedBox(height: 8),
                    SwitchListTile(
                      value: titolo.sempreVisibile,
                      title: Text(
                        t('Titolo sempre visibile', 'Always visible title'),
                      ),
                      subtitle: Text(
                        !titolo.equipaggiato
                            ? t(
                                'Indossa questo Titolo per mostrarne nome e leggenda a PNG e mostri.',
                                'Wear this Title to show its name and legend to NPCs and monsters.',
                              )
                            : !oculumTitleCanBeAlwaysVisible(titolo, [
                                ...titoli,
                                ...trattiRazziali,
                              ])
                            ? t(
                                'Un Titolo con Open attivabile indossato ha la priorità.',
                                'An equipped Title with an activatable Open takes priority.',
                              )
                            : t(
                                'Nome e leggenda sono pubblici. +6 punti bilanciati a grado 0, +6 per grado; +9 punti alla prima selezione evoluta, rimossi al cambio. Il precedente bonus ×1,3 resta sui bonus propri del titolo. Precedenza ai titoli evoluti, poi al tratto razziale primario.',
                                'Public name and legend. +6 balanced points at grade 0, +6 per grade; +9 on first evolved selection, removed on change. Existing ×1.3 applies to authored title bonuses. Evolved titles take priority, then the primary racial trait.',
                              ),
                      ),
                      onChanged:
                          oculumTitleCanBeAlwaysVisible(titolo, [
                            ...titoli,
                            ...trattiRazziali,
                          ])
                          ? (value) {
                              setState(() {
                                final previousVisible = titoloSempreVisibile;
                                final previousInitialBonusActive =
                                    previousVisible
                                        ?.evolvedVisibleBonusActive ==
                                    true;
                                final allTitles = [
                                  ...titoli,
                                  ...trattiRazziali,
                                ];
                                if (value) {
                                  for (final other in allTitles) {
                                    other.sempreVisibile = identical(
                                      other,
                                      titolo,
                                    );
                                  }
                                  for (final other in allTitles) {
                                    other.visibleSelectionManual = identical(
                                      other,
                                      titolo,
                                    );
                                  }
                                } else {
                                  titolo.sempreVisibile = false;
                                  titolo.visibleSelectionManual = false;
                                }
                                oculumNormalizeAlwaysVisibleTitles(
                                  allTitles,
                                  racialTraits: trattiRazziali,
                                );
                                final selected = titoloSempreVisibile;
                                aggiungiLog(
                                  'Titolo visibile: [${previousVisible?.nome ?? "nessuno"}] → [${selected?.nome ?? "nessuno"}]. '
                                  '${previousVisible != selected && previousInitialBonusActive ? "Il bonus iniziale +9 del titolo precedente è rimosso. " : ""}'
                                  'Bonus bilanciato: ${6 * (max(0, leggiNumero(gradoController)) + 1)} punti'
                                  '${selected?.evolvedVisibleBonusActive == true ? " +9 iniziali evoluti" : ""}.',
                                );
                              });
                              syncMasterInitiativeVisibleTitle(schedaCorrente);
                              programmaSalvataggio();
                            }
                          : null,
                    ),
                    if (titolo.sempreVisibile)
                      smallInfoText(
                        'Bonus titolo visibile: RES +${visibleTitleStatBonus('resilienza')} · VOL +${visibleTitleStatBonus('volonta')} · MAT +${visibleTitleStatBonus('materia')} · OCU +${visibleTitleStatBonus('oculum')}',
                        color: tertiaryColor,
                      ),
                  ],
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Buff @ Titolo', 'Title @ Buff'),
                    initialValue: titolo.buff,
                    onChanged: (value) => titolo.buff = value,
                    maxLines: 3,
                    helper:
                        '@HP+5 @HPTemp+Vol1/6 @ScudoOculum+5 @TiroAttacco+1',
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Skill aggiunta', 'Added Skill'),
                    initialValue: titolo.skill,
                    onChanged: (value) => titolo.skill = value,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  titleSkill(),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: () => usaSkillTitolo(titolo),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(t('Usa Skill del Titolo', 'Use Title Skill')),
                  ),
                  const SizedBox(height: 8),
                  skillButton(
                    'add',
                    t('Aggiungi Skill', 'Add Skill'),
                    read: () => TitleExtraSkillEntry(
                      nome: t('Nuova Skill del Titolo', 'New Title Skill'),
                    ),
                  ),
                  for (int i = 0; i < titolo.skillExtra.length; i++)
                    gothicPanel(
                      borderColor: tertiaryColor.withValues(alpha: 0.65),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          campoModello(
                            label: t('Nome Skill Extra', 'Extra Skill Name'),
                            initialValue: titolo.skillExtra[i].nome,
                            onChanged: (value) =>
                                titolo.skillExtra[i].nome = value,
                          ),
                          const SizedBox(height: 8),
                          campoModello(
                            label: t(
                              'Descrizione Skill Extra',
                              'Extra Skill Description',
                            ),
                            initialValue: titolo.skillExtra[i].descrizione,
                            onChanged: (value) {
                              titolo.skillExtra[i].descrizione = value;
                            },
                            maxLines: 3,
                          ),
                          const SizedBox(height: 8),
                          titleSkill(titolo.skillExtra[i]),
                          ElevatedButton.icon(
                            onPressed: () => usaSkillTitolo(
                              titolo,
                              skillExtra: titolo.skillExtra[i],
                            ),
                            icon: const Icon(Icons.play_arrow),
                            label: Text(
                              t('Usa Skill del Titolo', 'Use Title Skill'),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              onPressed: () {
                                setState(() {
                                  titolo.skillExtra.removeAt(i);
                                  aggiungiLog(
                                    'Skill extra rimossa da [${titolo.nome}].',
                                  );
                                });
                                programmaSalvataggio();
                              },
                              icon: const Icon(
                                Icons.delete,
                                color: Colors.redAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Punto Cieco', 'Blind Spot'),
                    initialValue: titolo.puntoCieco,
                    onChanged: (value) => titolo.puntoCieco = value,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  campoModello(
                    label: t('Richiede / Evoluzione', 'Requires / Evolution'),
                    initialValue: titolo.richiede,
                    onChanged: (value) => titolo.richiede = value,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text('Grado ${titolo.grade}'),
                      OutlinedButton.icon(
                        onPressed:
                            titolo.grade >= 12 ||
                                titolo.grade >= leggiNumero(gradoController)
                            ? null
                            : () async {
                                final allocation = await chooseGradeStatPoints(
                                  10,
                                );
                                if (allocation == null) return;
                                setState(() {
                                  titolo.grade++;
                                  for (final entry in allocation.entries) {
                                    titolo.gradeStatAllocation[entry.key] =
                                        (titolo.gradeStatAllocation[entry
                                                .key] ??
                                            0) +
                                        entry.value;
                                  }
                                  if (titolo.equipaggiato) {
                                    applicaBonusAttuali(
                                      resilienza: allocation['resilienza'] ?? 0,
                                      volonta: allocation['volonta'] ?? 0,
                                      materia: allocation['materia'] ?? 0,
                                      oculum: allocation['oculum'] ?? 0,
                                    );
                                  }
                                });
                                programmaSalvataggio();
                              },
                        icon: const Icon(Icons.upgrade),
                        label: Text(
                          t('Aumenta grado · +10', 'Raise grade · +10'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      statChip('RES', titolo.resilienza),
                      statChip('VOL', titolo.volonta),
                      statChip('MAT', titolo.materia),
                      statChip('OCU', titolo.oculum),
                      statChip('KARMA', titolo.karma),
                    ],
                  ),
                  const SizedBox(height: 16),
                  titleQuickCommandChips(titolo),
                  if (quickBonuses.isNotEmpty) const SizedBox(height: 12),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: campoModello(
                          label: '+ Res',
                          initialValue: titolo.resilienza.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            if (titolo.equipaggiato) {
                              applicaBonusAttuali(
                                resilienza: nuovo - titolo.resilienza,
                              );
                            }
                            titolo.resilienza = nuovo;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: campoModello(
                          label: '+ Vol',
                          initialValue: titolo.volonta.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            if (titolo.equipaggiato) {
                              applicaBonusAttuali(
                                volonta: nuovo - titolo.volonta,
                              );
                            }
                            titolo.volonta = nuovo;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: campoModello(
                          label: '+ Mat',
                          initialValue: titolo.materia.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            if (titolo.equipaggiato) {
                              applicaBonusAttuali(
                                materia: nuovo - titolo.materia,
                              );
                            }
                            titolo.materia = nuovo;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: campoModello(
                          label: '+ Ocu',
                          initialValue: titolo.oculum.toString(),
                          onChanged: (value) {
                            final nuovo = int.tryParse(value.trim()) ?? 0;
                            if (titolo.equipaggiato) {
                              applicaBonusAttuali(
                                oculum: nuovo - titolo.oculum,
                              );
                            }
                            titolo.oculum = nuovo;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('Karma Titolo', 'Title Karma'),
                    style: TextStyle(
                      color: tertiaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  karmaTitleEditorRow(
                    value: titolo.karma,
                    onChanged: (value) {
                      setState(() {
                        titolo.karma = value;
                      });
                      if (!trattoRazziale) {
                        syncMasterInitiativeVisibleTitle(schedaCorrente);
                      }
                      programmaSalvataggio();
                    },
                  ),
                  const SizedBox(height: 12),
                  conditionalBuffPanel(
                    title: t(
                      'Buff Condizionali del Titolo',
                      'Title Conditional Buffs',
                    ),
                    buffs: titolo.titleConditionalBuffs,
                    color: tertiaryColor,
                    appliesToCurrentStats: titolo.equipaggiato,
                  ),
                  Divider(color: tertiaryColor.withValues(alpha: 0.5)),
                  SwitchListTile(
                    value: titolo.evoluto,
                    title: Text(t('Evoluto', 'Evolved')),
                    subtitle: Text(
                      t(
                        'L’evoluzione abilita le Open. Puoi aggiungere Skill anche senza Open.',
                        'Evolution enables Opens. You can also add Skills without an Open.',
                      ),
                    ),
                    onChanged: (value) {
                      setState(() {
                        if (!value) disattivaOpenDelTitolo(titolo);
                        titolo.evoluto = value;
                        oculumNormalizeAlwaysVisibleTitles([
                          ...titoli,
                          ...trattiRazziali,
                        ], racialTraits: trattiRazziali);
                        if (value) {
                          final expText = assegnaEsperienzaOpenTitolo(titolo);
                          if (expText.isNotEmpty) {
                            risultato = expText.trim();
                            aggiungiLog(risultato);
                          }
                        }
                        aggiungiLog(
                          'Evoluzione titolo [${titolo.nome}]: ${value ? "attiva" : "disattivata"}. Titolo visibile: [${titoloSempreVisibile?.nome ?? "nessuno"}].',
                        );
                      });
                      syncMasterInitiativeVisibleTitle(schedaCorrente);
                      programmaSalvataggio();
                    },
                  ),
                  if (titolo.evoluto) ...[
                    campoModello(
                      label: t('Nome Open', 'Open Name'),
                      initialValue: titolo.openName,
                      onChanged: (value) => titolo.openName = value,
                    ),
                    const SizedBox(height: 8),
                    campoModello(
                      label: t('Descrizione Open', 'Open Description'),
                      initialValue: titolo.openDescription,
                      onChanged: (value) => titolo.openDescription = value,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    campoModello(
                      label: t('Open Buff @', 'Open @ Buff'),
                      initialValue: titolo.openBuff,
                      onChanged: (value) => titolo.openBuff = value,
                      maxLines: 2,
                      helper: '@Iniziativa+5 @TiroDifesa+1 @Danni+Vol/2 Fuoco',
                      showCommandHelp: true,
                    ),
                    const SizedBox(height: 8),
                    campoModello(
                      label: t('Open Skill', 'Open Skill'),
                      initialValue: titolo.openSkill,
                      onChanged: (value) {
                        titolo.openSkill = value;
                        titolo.openSkillConfig?.descrizione = value;
                      },
                      maxLines: 2,
                      showCommandHelp: true,
                    ),
                    openEditors(),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => usaOpen(titolo),
                      icon: Icon(
                        titolo.openAttiva
                            ? Icons.lock_open
                            : Icons.auto_awesome,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: titolo.openAttiva
                            ? tertiaryColor
                            : secondaryColor,
                        foregroundColor: titolo.openAttiva
                            ? Colors.black
                            : Colors.white,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      label: Text(
                        titolo.openAttiva
                            ? t('Open Attiva', 'Open Active')
                            : t('Usa Open', 'Use Open'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    conditionalBuffPanel(
                      title: t(
                        'Buff Condizionali della Open',
                        'Open Conditional Buffs',
                      ),
                      buffs: titolo.openConditionalBuffs,
                      color: primaryColor,
                      appliesToCurrentStats:
                          titolo.equipaggiato && titolo.openAttiva,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        plusEyeButton(
                          label: t('Aggiungi Open', 'Add Open'),
                          subtitle: '$openExtraCount/12',
                          color: tertiaryColor,
                          onTap: () => aggiungiOpenExtra(titolo),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (int i = 0; i < titolo.openExtra.length; i++)
                      gothicPanel(
                        borderColor: titolo.openExtra[i].attiva
                            ? tertiaryColor
                            : primaryColor.withValues(alpha: 0.6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            campoModello(
                              label: t('Nome Open Extra', 'Extra Open Name'),
                              initialValue: titolo.openExtra[i].nome,
                              onChanged: (value) =>
                                  titolo.openExtra[i].nome = value,
                            ),
                            const SizedBox(height: 8),
                            campoModello(
                              label: t('Descrizione', 'Description'),
                              initialValue: titolo.openExtra[i].descrizione,
                              onChanged: (value) {
                                titolo.openExtra[i].descrizione = value;
                              },
                              maxLines: 2,
                            ),
                            const SizedBox(height: 8),
                            campoModello(
                              label: t(
                                'Buff @ Open Extra',
                                'Extra Open @ Buff',
                              ),
                              initialValue: titolo.openExtra[i].openBuff,
                              onChanged: (value) {
                                titolo.openExtra[i].openBuff = value;
                              },
                              maxLines: 2,
                              helper: '@HP+5 @Scudo+3 @ScudoOculum+5',
                              showCommandHelp: true,
                            ),
                            const SizedBox(height: 8),
                            campoModello(
                              label: t('Open Skill', 'Open Skill'),
                              initialValue: titolo.openExtra[i].openSkill,
                              onChanged: (value) {
                                titolo.openExtra[i].openSkill = value;
                                titolo
                                        .openExtra[i]
                                        .openSkillConfig
                                        ?.descrizione =
                                    value;
                              },
                              maxLines: 2,
                              showCommandHelp: true,
                            ),
                            openEditors(titolo.openExtra[i]),
                            const SizedBox(height: 10),
                            conditionalBuffPanel(
                              title: t(
                                'Buff Condizionali Open Extra',
                                'Extra Open Conditional Buffs',
                              ),
                              buffs: titolo.openExtra[i].conditionalBuffs,
                              color: tertiaryColor,
                              appliesToCurrentStats:
                                  titolo.equipaggiato &&
                                  titolo.openExtra[i].attiva,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => usaOpen(
                                      titolo,
                                      openExtra: titolo.openExtra[i],
                                    ),
                                    icon: Icon(
                                      titolo.openExtra[i].attiva
                                          ? Icons.lock_open
                                          : Icons.auto_awesome,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          titolo.openExtra[i].attiva
                                          ? tertiaryColor
                                          : secondaryColor,
                                      foregroundColor:
                                          titolo.openExtra[i].attiva
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                    label: Text(
                                      titolo.openExtra[i].attiva
                                          ? t('Attiva', 'Active')
                                          : t('Usa', 'Use'),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      if (titolo.openExtra[i].attiva &&
                                          titolo.equipaggiato) {
                                        rimarginaHpDaAumentoResilienza(
                                          -extraOpenRuntimeResilienzaBonus(
                                            titolo.openExtra[i],
                                          ),
                                        );
                                      }
                                      titolo.openExtra.removeAt(i);
                                      aggiungiLog(
                                        'Open extra rimossa da [${titolo.nome}].',
                                      );
                                    });
                                    programmaSalvataggio();
                                  },
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ]
              : const <Widget>[],
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (details) =>
          showTitleContextMenu(details.globalPosition),
      onLongPressStart: (details) =>
          showTitleContextMenu(details.globalPosition),
      child: card,
    );
  }

  Widget createTitlePanel() {
    final sectionId = 'titles_create_form';
    final expanded = _expandedFunctionSections.contains(sectionId);
    const createColor = Color(0xFF7EE7C8);

    return gothicPanel(
      borderColor: createColor,
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: sheetExpansionKey(sectionId),
          initiallyExpanded: expanded,
          onExpansionChanged: (value) {
            if (!mounted) return;
            setState(() {
              if (value) {
                _expandedFunctionSections.add(sectionId);
              } else {
                _expandedFunctionSections.remove(sectionId);
              }
            });
          },
          tilePadding: const EdgeInsets.fromLTRB(12, 4, 10, 4),
          childrenPadding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
          iconColor: createColor,
          collapsedIconColor: createColor,
          leading: const Icon(Icons.add_circle_outline, color: createColor),
          title: Text(
            t('Crea Nuovo Titolo', 'Create New Title'),
            style: TextStyle(
              color: createColor,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            t(
              'I Titoli sono memoria, reputazione, ferite, benedizioni e identita. Possono dare bonus, malus, skill, Open e Punto Cieco.',
              'Titles are memory, reputation, wounds, blessings and identity. They can grant bonuses, penalties, skills, Opens and Blind Spots.',
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade300,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: expanded
              ? [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      smallInfoText(
                        t(
                          'I Titoli sono memoria, reputazione, ferite, benedizioni e identità. Possono dare bonus, malus, skill, Open e Punto Cieco.',
                          'Titles are memory, reputation, wounds, blessings and identity. They can grant bonuses, penalties, skills, Opens and Blind Spots.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Nome Titolo', 'Title Name'),
                        controller: titoloNomeController,
                        numero: false,
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Tipo', 'Type'),
                        controller: titoloTipoController,
                        numero: false,
                      ),
                      const SizedBox(height: 6),
                      smallInfoText(
                        t(
                          'Categorie regole: ${titleCategoryOrder.join(', ')}. Se Tipo è Tratto razziale, Razza o Sottorazza, viene salvato nei Tratti Razziali.',
                          'Rule categories: ${titleCategoryOrder.join(', ')}. If Type is Racial Trait, Race or Subrace, it is saved into Racial Traits.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Ottenimento', 'Obtained'),
                        controller: titoloOttenimentoController,
                        numero: false,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Leggenda', 'Legend'),
                        controller: titoloLeggendaController,
                        numero: false,
                        maxLines: 5,
                        helper: t(
                          'Scrivi la storia, la memoria o la diceria legata a questo Titolo.',
                          'Write the story, memory, or tale connected to this Title.',
                        ),
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Buff @ Titolo', 'Title @ Buff'),
                        controller: titoloBuffController,
                        numero: false,
                        maxLines: 3,
                        helper:
                            '@HP+5 @HPTemp+Vol1/6 @ScudoOculum+5 @TiroAttacco+1',
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Skill Aggiunta', 'Added Skill'),
                        controller: titoloSkillController,
                        numero: false,
                        maxLines: 3,
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t('Punto Cieco', 'Blind Spot'),
                        controller: titoloPuntoCiecoController,
                        numero: false,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 12),
                      campoTesto(
                        label: t(
                          'Richiede / Evoluzione',
                          'Requires / Evolution',
                        ),
                        controller: titoloRichiedeController,
                        numero: false,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: campoTesto(
                              label: '+ Res',
                              controller: titoloResController,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: campoTesto(
                              label: '+ Vol',
                              controller: titoloVolController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: campoTesto(
                              label: '+ Mat',
                              controller: titoloMatController,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: campoTesto(
                              label: '+ Ocu',
                              controller: titoloOcuController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'Karma del Titolo: ${titoloKarmaController.text}',
                          'Title Karma: ${titoloKarmaController.text}',
                        ),
                        style: TextStyle(
                          color: coloreTestoKarma(
                            leggiKarmaTitolo(titoloKarmaController),
                          ),
                          fontWeight: FontWeight.bold,
                          shadows: ombraKarma(
                            leggiKarmaTitolo(titoloKarmaController),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      karmaTitleEditorRow(
                        value: leggiKarmaTitolo(titoloKarmaController),
                        onChanged: (value) {
                          modificaKarmaTitolo(titoloKarmaController, value);
                        },
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile(
                        value: nuovoTitoloEvoluto,
                        title: Text(
                          t(
                            'Titolo Evoluto con Open',
                            'Evolved Title with Open',
                          ),
                        ),
                        subtitle: Text(
                          t(
                            'Attiva se il Titolo ha già una forma evoluta o una Open.',
                            'Enable if the Title already has an evolved form or an Open.',
                          ),
                        ),
                        onChanged: (value) {
                          setState(() => nuovoTitoloEvoluto = value);
                          programmaSalvataggio();
                        },
                      ),
                      if (nuovoTitoloEvoluto) ...[
                        campoTesto(
                          label: t('Nome Open', 'Open Name'),
                          controller: titoloOpenNameController,
                          numero: false,
                        ),
                        const SizedBox(height: 12),
                        campoTesto(
                          label: t('Descrizione Open', 'Open Description'),
                          controller: titoloOpenDescriptionController,
                          numero: false,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),
                        campoTesto(
                          label: t('Open Buff @', 'Open @ Buff'),
                          controller: titoloOpenBuffController,
                          numero: false,
                          maxLines: 3,
                          helper:
                              '@Iniziativa+5 @TiroDifesa+1 @Danni+Vol/2 Fuoco',
                        ),
                        const SizedBox(height: 12),
                        campoTesto(
                          label: t('Open Skill', 'Open Skill'),
                          controller: titoloOpenSkillController,
                          numero: false,
                          maxLines: 3,
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: creaTitolo,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: tertiaryColor,
                          foregroundColor:
                              tertiaryColor.computeLuminance() > 0.45
                              ? Colors.black
                              : Colors.white,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        child: Text(t('Crea Titolo', 'Create Title')),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: trattiRazziali.length >= 13
                            ? null
                            : creaTrattoRazziale,
                        icon: const Icon(Icons.diversity_3),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor:
                              primaryColor.computeLuminance() > 0.45
                              ? Colors.black
                              : Colors.white,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        label: Text(
                          t(
                            'Crea come Tratto Razziale (${trattiRazziali.length}/13)',
                            'Create as Racial Trait (${trattiRazziali.length}/13)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ]
              : const <Widget>[],
        ),
      ),
    );
  }

  Widget racialTraitsPanel() {
    return functionAnchor(
      'titles_racial_traits',
      gothicPanel(
        borderColor: const Color(0xFF7EE7C8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.diversity_3, color: Color(0xFF7EE7C8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t(
                      'Tratti razziali: razze e sottorazze',
                      'Racial traits: races and subraces',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF7EE7C8),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  '${trattiRazziali.length}/13',
                  style: const TextStyle(
                    color: Color(0xFF7EE7C8),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'Funzionano come Titoli veri: se equipaggiati aggiungono bonus, comandi @, Open e buff condizionali, ma usano 13 slot separati dai Titoli normali.',
                'They work like real Titles: when equipped they add bonuses, @ commands, Opens and conditional buffs, but use 13 slots separate from normal Titles.',
              ),
            ),
            const SizedBox(height: 8),
            smallInfoText(
              t(
                'La Razza visibile nella Scheda usa il campo Razza; se resta vuoto, mostra il primo Tratto razziale inserito.',
                'The visible Race on the Sheet uses the Race field; if empty, it shows the first inserted Racial Trait.',
              ),
              color: primaryColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget titlesPageEfficient() {
    final equipaggiati = titoli.where((x) => x.equipaggiato).length;
    final openAttive =
        titoli.where((x) => x.openAttiva).length +
        titoli.fold<int>(
          0,
          (somma, titolo) =>
              somma + titolo.openExtra.where((open) => open.attiva).length,
        );
    final titleIndicesByCategory = <String, List<int>>{
      for (final category in titleCategoryOrder) category: <int>[],
    };

    for (int i = 0; i < titoli.length; i++) {
      final category = normalizeTitleCategory(titoli[i].tipo);
      titleIndicesByCategory.putIfAbsent(category, () => <int>[]).add(i);
    }

    final fullWidthIndexes = <int>{0, 3, 4, 5};
    final builders = <WidgetBuilder>[
      (_) => functionAnchor(
        'titles_root',
        Row(
          children: [
            Expanded(child: sectionTitle(t('Titoli', 'Titles'))),
            conditionImpactIndicator(target: OculumConditionTarget.titoli),
          ],
        ),
      ),
      (_) => titlesSummaryPanelEfficient(equipaggiati, openAttive),
      (_) => functionAnchor(
        'titles_quick_commands',
        titlesQuickCommandsPanelEfficient(),
      ),
      (_) => titlesFateCheckPanelEfficient(),
      (_) => functionAnchor('titles_create', createTitlePanel()),
      (_) => racialTraitsPanel(),
    ];

    if (trattiRazziali.isEmpty) {
      builders.add(
        (_) => Padding(
          padding: const EdgeInsets.only(left: 6, right: 6, bottom: 10),
          child: smallInfoText(
            t('Nessun tratto razziale inserito.', 'No racial trait inserted.'),
          ),
        ),
      );
    } else {
      for (int i = 0; i < trattiRazziali.length; i++) {
        final traitIndex = i;
        builders.add(
          (_) => RepaintBoundary(
            key: ValueKey('racial_trait_${currentSheetScrollId()}_$traitIndex'),
            child: functionAnchor(
              titleEditorAnchorId(
                trattiRazziali[traitIndex],
                trattoRazziale: true,
              ),
              titleCard(
                trattiRazziali[traitIndex],
                traitIndex,
                trattoRazziale: true,
              ),
            ),
          ),
        );
      }
    }

    for (final category in titleCategoryOrder) {
      final categoryName = category;
      final indexes = titleIndicesByCategory[categoryName] ?? const <int>[];
      fullWidthIndexes.add(builders.length);
      builders.add(
        (_) => functionAnchor(
          'titles_category_${titleCategorySlug(categoryName)}',
          titleCategoryHeader(categoryName, indexes.length),
        ),
      );

      if (indexes.isEmpty) {
        builders.add(
          (_) => Padding(
            padding: const EdgeInsets.only(left: 6, right: 6, bottom: 10),
            child: smallInfoText(
              t(
                'Nessun titolo in questa categoria.',
                'No title in this category.',
              ),
            ),
          ),
        );
      } else {
        for (final index in indexes) {
          final titleIndex = index;
          builders.add(
            (_) => RepaintBoundary(
              key: ValueKey('title_card_${currentSheetScrollId()}_$titleIndex'),
              child: functionAnchor(
                titleEditorAnchorId(titoli[titleIndex]),
                titleCard(titoli[titleIndex], titleIndex),
              ),
            ),
          );
        }
      }
    }

    return responsivePageBuilder(
      pageKey: 'titles',
      builders: builders,
      fullWidthIndexes: fullWidthIndexes,
      maxColumns: 2,
      minColumnWidth: 380,
      cacheExtent: 420,
    );
  }

  Widget titlesSummaryPanelEfficient(int equipaggiati, int openAttive) {
    return gothicPanel(
      borderColor: primaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          smallInfoText(
            t(
              'Apri un Titolo dalla tendina per modificarlo. Usa l\'icona a sinistra per equipaggiarlo o rimuoverlo. I Titoli equipaggiati sommano i loro bonus alle statistiche totali.',
              'Open a Title dropdown to edit it. Use the icon on the left to equip or remove it. Equipped Titles add their bonuses to total stats.',
            ),
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'Regola fight: i Titoli non si cambiano durante un fight; cio che e stato consumato o attivato resta contato fino alla fine.',
              'Fight rule: Titles cannot be changed during a fight; anything consumed or activated remains counted until the end.',
            ),
            color: tertiaryColor,
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: showTitleSlots,
            child: Text(
              '${t('Titoli indossati', 'Equipped titles')}: $equipaggiati / ${titoli.length}',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Slot Apprendimento: ${learningTitleSlotCapacity()} · 1 iniziale + Grado',
          ),
          const SizedBox(height: 8),
          Text('${t('Open attive', 'Active Opens')}: $openAttive'),
          const SizedBox(height: 8),
          Text(
            '${t('Buff attivi', 'Active buffs')}: '
            'RES ${buffResilienza() >= 0 ? '+' : ''}${buffResilienza()}   '
            'VOL ${buffVolonta() >= 0 ? '+' : ''}${buffVolonta()}   '
            'MAT ${buffMateria() >= 0 ? '+' : ''}${buffMateria()}   '
            'OCU ${buffOculum() >= 0 ? '+' : ''}${buffOculum()}   '
            'KARMA ${karmaTitoli() >= 0 ? '+' : ''}${karmaTitoli()}',
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget titlesQuickCommandsPanelEfficient() {
    return gothicPanel(
      borderColor: tertiaryColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Comandi rapidi Titoli', 'Title quick commands'),
            style: TextStyle(
              color: tertiaryColor,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            '@VC+10, @Difesa+15, @Danni-5, @Scudo+10, @CM-2, @Res+1, @Vol+1, @Mat+1, @Ocu+1',
            color: primaryColor,
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'I comandi vengono applicati solo dai Titoli equipaggiati. Open e buff condizionali valgono quando sono attivi.',
              'Commands apply only from equipped Titles. Opens and conditional buffs count when active.',
            ),
          ),
        ],
      ),
    );
  }

  Widget titlesFateCheckPanelEfficient() {
    final fateColor = titleCategoryColor('Titoli del Fato');
    return gothicPanel(
      borderColor: fateColor,
      child: ElevatedButton.icon(
        onPressed: controllaTitoliDelFatoAutomatici,
        icon: const Icon(Icons.auto_awesome),
        style: ElevatedButton.styleFrom(
          backgroundColor: fateColor,
          foregroundColor: fateColor.computeLuminance() > 0.45
              ? Colors.black
              : Colors.white,
          minimumSize: const Size.fromHeight(48),
        ),
        label: Text(
          t(
            'Controlla Titoli del Fato dalle Art',
            'Check Fate Titles from Arts',
          ),
        ),
      ),
    );
  }

  Widget titlesPage() {
    final equipaggiati = titoli.where((x) => x.equipaggiato).length;
    final openAttive =
        titoli.where((x) => x.openAttiva).length +
        titoli.fold(
          0,
          (somma, titolo) =>
              somma + titolo.openExtra.where((open) => open.attiva).length,
        );
    final titleIndicesByCategory = <String, List<int>>{
      for (final category in titleCategoryOrder) category: <int>[],
    };

    for (int i = 0; i < titoli.length; i++) {
      final category = normalizeTitleCategory(titoli[i].tipo);
      titleIndicesByCategory.putIfAbsent(category, () => <int>[]).add(i);
    }

    return responsivePageList(
      pageKey: 'titles',
      maxColumns: 2,
      minColumnWidth: 350,
      fullWidthIndexes: const <int>{0, 6},
      children: [
        functionAnchor(
          'titles_root',
          Row(
            children: [
              Expanded(child: sectionTitle(t('Titoli', 'Titles'))),
              conditionImpactIndicator(target: OculumConditionTarget.titoli),
            ],
          ),
        ),
        gothicPanel(
          borderColor: primaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              smallInfoText(
                t(
                  'Apri un Titolo dalla tendina per modificarlo. Usa l\'icona a sinistra per equipaggiarlo o rimuoverlo. I Titoli equipaggiati sommano i loro bonus alle statistiche totali.',
                  'Open a Title dropdown to edit it. Use the icon on the left to equip or remove it. Equipped Titles add their bonuses to total stats.',
                ),
              ),
              const SizedBox(height: 6),
              smallInfoText(
                t(
                  'Regola fight: i Titoli non si cambiano durante un fight; cio che e stato consumato o attivato resta contato fino alla fine.',
                  'Fight rule: Titles cannot be changed during a fight; anything consumed or activated remains counted until the end.',
                ),
                color: tertiaryColor,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: showTitleSlots,
                child: Text(
                  '${t('Titoli indossati', 'Equipped titles')}: $equipaggiati / ${titoli.length}',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Slot Apprendimento: ${learningTitleSlotCapacity()} · 1 iniziale + Grado',
              ),
              const SizedBox(height: 8),
              Text('${t('Open attive', 'Active Opens')}: $openAttive'),
              const SizedBox(height: 8),
              Text(
                '${t('Buff attivi', 'Active buffs')}: '
                'RES ${buffResilienza() >= 0 ? '+' : ''}${buffResilienza()}   '
                'VOL ${buffVolonta() >= 0 ? '+' : ''}${buffVolonta()}   '
                'MAT ${buffMateria() >= 0 ? '+' : ''}${buffMateria()}   '
                'OCU ${buffOculum() >= 0 ? '+' : ''}${buffOculum()}   '
                'KARMA ${karmaTitoli() >= 0 ? '+' : ''}${karmaTitoli()}',
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        functionAnchor(
          'titles_quick_commands',
          gothicPanel(
            borderColor: tertiaryColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('Comandi rapidi Titoli', 'Title quick commands'),
                  style: TextStyle(
                    color: tertiaryColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 8),
                smallInfoText(
                  '@VC+10, @Difesa+15, @Danni-5, @Scudo+10, @CM-2, @Res+1, @Vol+1, @Mat+1, @Ocu+1',
                  color: primaryColor,
                ),
                const SizedBox(height: 6),
                smallInfoText(
                  t(
                    'I comandi vengono applicati solo dai Titoli equipaggiati. Open e buff condizionali valgono quando sono attivi.',
                    'Commands apply only from equipped Titles. Opens and conditional buffs count when active.',
                  ),
                ),
              ],
            ),
          ),
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: ElevatedButton.icon(
            onPressed: controllaTitoliDelFatoAutomatici,
            icon: const Icon(Icons.auto_awesome),
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            label: Text(
              t(
                'Controlla Titoli del Fato dalle Art',
                'Check Fate Titles from Arts',
              ),
            ),
          ),
        ),
        functionAnchor('titles_create', createTitlePanel()),
        racialTraitsPanel(),
        if (trattiRazziali.isEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 6, right: 6, bottom: 10),
            child: smallInfoText(
              t(
                'Nessun tratto razziale inserito.',
                'No racial trait inserted.',
              ),
            ),
          )
        else
          for (int i = 0; i < trattiRazziali.length; i++)
            functionAnchor(
              titleEditorAnchorId(trattiRazziali[i], trattoRazziale: true),
              titleCard(trattiRazziali[i], i, trattoRazziale: true),
            ),
        for (final category in titleCategoryOrder) ...[
          functionAnchor(
            'titles_category_${titleCategorySlug(category)}',
            titleCategoryHeader(
              category,
              titleIndicesByCategory[category]?.length ?? 0,
            ),
          ),
          if ((titleIndicesByCategory[category] ?? const <int>[]).isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 6, right: 6, bottom: 10),
              child: smallInfoText(
                t(
                  'Nessun titolo in questa categoria.',
                  'No title in this category.',
                ),
              ),
            )
          else
            for (final index in titleIndicesByCategory[category]!)
              functionAnchor(
                titleEditorAnchorId(titoli[index]),
                titleCard(titoli[index], index),
              ),
        ],
      ],
    );
  }

  // =====================================================
  // INVENTARIO
  // =====================================================

  Widget inventoryFieldGrid(List<Widget> children, {double minWidth = 180}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = max(1, constraints.maxWidth ~/ minWidth);
        const spacing = 8.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }

  Widget inventoryModeToggle({
    required String label,
    required String subtitle,
    required bool value,
    required IconData icon,
    required Color color,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onChanged(!value),
        child: Ink(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: value
                ? color.withValues(alpha: 0.16)
                : const Color(0xFF080A12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: value ? color : primaryColor.withValues(alpha: 0.42),
            ),
          ),
          child: Row(
            children: [
              Icon(value ? Icons.check_circle : icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cleanUiText(label),
                      style: TextStyle(
                        color: value ? color : Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cleanUiText(subtitle),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 11,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String itemCombatLabel(InventoryItem item) {
    if (item.arma && item.protegge) {
      return item.equipaggiata
          ? t('Arma / Protezione equipaggiata', 'Equipped weapon / protection')
          : t('Arma / Protezione', 'Weapon / protection');
    }
    if (item.arma) {
      return item.equipaggiata
          ? t('Arma equipaggiata', 'Equipped weapon')
          : t('Arma non equipaggiata', 'Unequipped weapon');
    }
    if (item.protegge) {
      return item.equipaggiata
          ? t('Protezione equipaggiata', 'Equipped protection')
          : t('Protezione non equipaggiata', 'Unequipped protection');
    }
    return t('Oggetto', 'Item');
  }

  Widget inventoryPageEfficient() {
    final builders = <WidgetBuilder>[
      (_) => functionAnchor(
        'inventory_root',
        sectionTitle(t('Inventario', 'Inventory')),
      ),
      (_) => inventoryQuickDropdownPanel(),
      (_) => merchantQuickPanel(),
      (_) => inventoryCapacityPanelEfficient(),
      (_) => partyChestPanel(),
      (_) => inventoryAddItemPanelEfficient(),
      if (haPermessiMaster) (_) => masterItemGiftPanel(),
      (_) => pawnGuardiansPanel(),
    ];

    for (int i = 0; i < inventario.length; i++) {
      final itemIndex = i;
      builders.add(
        (_) => RepaintBoundary(
          key: ValueKey('inventory_item_${currentSheetScrollId()}_$itemIndex'),
          child: inventoryItemCardEfficient(itemIndex),
        ),
      );
    }

    return responsivePageBuilder(
      pageKey: 'inventory',
      builders: builders,
      fullWidthIndexes: const <int>{0},
      maxColumns: 2,
      minColumnWidth: 360,
      cacheExtent: 420,
    );
  }

  List<InventoryItem> _masterGiftCatalog({bool applyFilters = true}) {
    final unique = <String, InventoryItem>{};
    void add(InventoryItem item) {
      if (item.nome.trim().isEmpty) return;
      final normalized = item.toJson()
        ..['quantita'] = 1
        ..['equipaggiata'] = false;
      final key = jsonEncode(normalized);
      unique.putIfAbsent(key, () => InventoryItem.fromJson(normalized));
    }

    add(oculumAntiCorruptionStone());
    add(oculumResurrectionStone());
    add(oculumRhinoStoneguardScroll());
    for (final piece in oculumLunarSymbolPieces()) {
      add(piece);
    }
    for (final echo in oculumMonsterEchoScrolls) {
      for (var grade = 0; grade <= 12; grade++) {
        add(oculumMonsterEchoScrollItem(echo.id, grade));
      }
    }
    for (final technique in oculumTechniqueScrolls) {
      for (var grade = 0; grade <= 12; grade++) {
        add(oculumTechniqueScrollItem(technique, grade));
      }
    }
    for (final element in allDamageElementIds()) {
      for (var grade = 0; grade <= 12; grade++) {
        add(
          oculumScrollItem(element, elementDisplayName(element), grade, 'auto'),
        );
      }
    }

    for (var grade = 0; grade <= 12; grade++) {
      add(oculumShadowLivingScrollItem(grade));
    }

    for (final item in inventario) {
      add(item);
    }
    for (var sheet = 0; sheet < schedePersonaggio.length; sheet++) {
      if (sheet == schedaCorrente) continue;
      for (final raw in _sheetMapList(sheet, 'inventario')) {
        try {
          add(InventoryItem.fromJson(raw));
        } catch (_) {
          /* Ignore malformed legacy entries. */
        }
      }
    }
    for (final offer in ensureMerchantStock()) {
      if (readIntValue(offer['remaining'], fallback: 1) <= 0) continue;
      if ('${offer['kind'] ?? ''}' == 'title_item') {
        for (final type in ['arma', 'armatura', 'scudo', 'scudo_offensivo']) {
          try {
            add(merchantItemFromOffer(offer, titleType: type));
          } catch (_) {
            /* Ignore invalid offer variants. */
          }
        }
      } else {
        try {
          add(merchantItemFromOffer(offer));
        } catch (_) {
          /* Ignore unsupported offers. */
        }
      }
    }
    for (final recipe in [...recipes, ...personalRecipes]) {
      if (recipe.resultName.trim().isEmpty) continue;
      final grams =
          double.tryParse(recipe.resultGrams.replaceAll(',', '.')) ?? 0;
      final bonuses = oculumCraftedEquipmentBonuses(recipe);
      add(
        InventoryItem(
          nome: recipe.resultName,
          peso: grams / 1000,
          quantita: 1,
          note: recipe.resultDescription,
          arma: recipe.forgeTarget == 'weapon' || recipe.forgeTarget == 'arma',
          protegge:
              recipe.forgeTarget == 'armor' ||
              recipe.forgeTarget == 'protezione',
          bonusDanno: bonuses.damage,
          bonusDifesa: bonuses.defense,
          elementoDanno: bonuses.element,
          gradoOggetto: bonuses.grade,
          gradoRichiesto: bonuses.grade,
          monsterLoot: oculumCraftedEquipmentSkillData(recipe),
        ),
      );
    }
    final materialLevels = oculumDefaultMaterialLevels();
    for (final material in [
      ...oculumAuthoredMaterials,
      ...oculumAdditionalCraftingMaterials,
    ]) {
      final materialLevel = materialLevels[material.id] ?? 0;
      add(
        InventoryItem(
          nome: material.name,
          peso: material.minKg,
          quantita: 1,
          livelloOggetto: materialLevel,
          note:
              '${material.effect} Grado: ${material.grade < 0 ? 'variabile' : material.grade}. '
              'Peso configurabile: ${material.minKg}–${material.maxKg} kg.',
          gradoOggetto: max(0, material.grade),
          gradoRichiesto: max(0, material.grade),
          craftData: {
            'material': material.id,
            'materialGrade': max(0, material.grade),
            'materialLevel': materialLevel,
            'active': false,
            'activeBuff': material.active,
            'effect': material.effect,
            'grams': (material.minKg * 1000).round(),
          },
        ),
      );
    }
    for (final monster in monsterBookEntries) {
      for (final raw in monster.inventoryItems) {
        try {
          add(InventoryItem.fromJson(Map<String, dynamic>.from(raw)));
        } catch (_) {
          /* Ignore malformed legacy monster equipment. */
        }
      }
      final mammuth = monster.id.startsWith('mammuth_in_decomposizione');
      final drops = mammuth
          ? const <String>['Ossa di mammuth putrido']
          : monster.dropIds.map(oculumMonsterDropName);
      for (final drop in drops) {
        if (drop.trim().isEmpty) continue;
        add(
          InventoryItem(
            nome: drop,
            peso: 0,
            quantita: 1,
            note: 'Materiale/drop canonico di ${monster.nameIt}.',
            monsterLoot: {
              'monsterId': monster.id,
              'monsterName': monster.nameIt,
              'material': true,
              'weaponBonus': 0,
              'armorBonus': 0,
            },
          ),
        );
      }
    }
    for (final entry in oculumStatGemNames.entries) {
      add(
        InventoryItem(
          nome: entry.value,
          peso: .1,
          quantita: 1,
          statGemStat: entry.key,
          statGemDieFaces: 1,
          note:
              'Gemma consumabile di ${entry.key}. Il Master può configurarne quantità e dado.',
        ),
      );
    }
    final items = unique.values.toList()
      ..sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    if (!applyFilters) return items;
    final query = masterItemSearchController.text;
    return OculumInventorySearchIndex(items).search(
      query: query,
      category: masterItemCategoryFilter,
      grade: masterItemGradeFilter,
      preferredElements: query.trim().isEmpty
          ? const {}
          : usableSheetSearchElements(),
    );
  }

  List<Map<String, dynamic>> _masterOnlinePlayers() => realtimeUsers
      .where(
        (user) =>
            '${user['role'] ?? ''}'.toLowerCase() == 'player' &&
            '${user['campaignId'] ?? ''}' == activeCampaignId &&
            '${user['activeSheetTag'] ?? ''}'.trim().isNotEmpty,
      )
      .toList();

  Widget masterItemGiftPanel({bool initiallyExpanded = false}) =>
      dropdownSection(
        title: t('Aggiungi oggetto', 'Add item'),
        subtitle: t(
          'Apri il catalogo completo solo quando vuoi assegnare un oggetto.',
          'Open the complete catalog when you want to grant an item.',
        ),
        icon: Icons.add_box_outlined,
        borderColor: tertiaryColor,
        sectionId: 'master_item_gifts',
        initiallyExpanded: initiallyExpanded,
        childBuilder: (_) => _OculumMasterCatalogBrowser(
          owner: this,
          loadItems: () => _masterGiftCatalog(applyFilters: false),
        ),
      );

  Future<void> _chooseCatalogDestination(InventoryItem item) async {
    final quantityController = TextEditingController(text: '1');
    final quantity = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF121018),
        title: Text(t('Quantità: ${item.nome}', 'Quantity: ${item.nome}')),
        content: TextField(
          controller: quantityController,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: t('Quantità da aggiungere', 'Quantity to add'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Annulla', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(quantityController.text.trim());
              if (parsed != null && parsed > 0 && parsed <= 1000000) {
                Navigator.pop(ctx, parsed);
              }
            },
            child: Text(t('Continua', 'Continue')),
          ),
        ],
      ),
    );
    quantityController.dispose();
    if (!mounted || quantity == null) return;
    final players = realtimeService?.isConnected == true
        ? _masterOnlinePlayers()
        : <Map<String, dynamic>>[];
    final destination = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF121018),
        title: Text(
          t('Destinazione: ${item.nome}', 'Destination: ${item.nome}'),
          style: TextStyle(color: tertiaryColor),
        ),
        content: SizedBox(
          width: 440,
          height: 480,
          child: ListView(
            children: [
              for (var i = 0; i < schedePersonaggio.length; i++)
                ListTile(
                  leading: const Icon(
                    Icons.description,
                    color: Colors.amberAccent,
                  ),
                  title: Text(
                    nomeSchedaPersonaggio(i),
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    t('Scheda locale', 'Local sheet'),
                    style: const TextStyle(color: Colors.white60),
                  ),
                  onTap: () =>
                      Navigator.pop(ctx, {'type': 'local', 'index': i}),
                ),
              if (players.isNotEmpty) const Divider(color: Colors.white24),
              for (final user in players)
                ListTile(
                  leading: const Icon(Icons.person, color: Colors.tealAccent),
                  title: Text(
                    '${user['playerName'] ?? 'Giocatore'}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    '${user['activeSheetTag']}',
                    style: const TextStyle(color: Colors.white60),
                  ),
                  onTap: () =>
                      Navigator.pop(ctx, {'type': 'online', 'user': user}),
                ),
              if (players.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: smallInfoText(
                    t(
                      'Nessun giocatore online al momento. Puoi comunque scegliere una scheda locale.',
                      'No players online right now. You can still choose a local sheet.',
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Annulla', 'Cancel')),
          ),
        ],
      ),
    );
    if (destination == null) return;
    if (destination['type'] == 'local') {
      await _addCatalogItemToLocalSheet(
        item,
        destination['index'] as int,
        quantity,
      );
      return;
    }
    final target = destination['user'] as Map<String, dynamic>;
    final service = realtimeService;
    final targetTag = '${target['activeSheetTag'] ?? ''}'.trim();
    if (service?.isConnected != true || targetTag.isEmpty) return;
    final gift = InventoryItem.fromJson(item.toJson())
      ..quantita = quantity
      ..equipaggiata = false;
    final sent = await service!.sendItemGift({
      'deliveryId': 'item_${DateTime.now().microsecondsSinceEpoch}',
      'campaignId': activeCampaignId,
      'senderTag': sheetTagAt(schedaCorrente),
      'senderName': realtimeDisplayName(),
      'senderRole': realtimeLocalRole(),
      'receiverTag': targetTag,
      'item': gift.toJson(),
    });
    if (sent && mounted) {
      setState(() {
        risultato = t(
          'Oggetto inviato a ${target['playerName'] ?? 'giocatore'}.',
          'Item sent to ${target['playerName'] ?? 'player'}.',
        );
        aggiungiLog(risultato);
      });
    }
  }

  Future<void> _addCatalogItemToLocalSheet(
    InventoryItem item,
    int sheetIndex,
    int quantity,
  ) async {
    if (sheetIndex < 0 || sheetIndex >= schedePersonaggio.length) return;
    final gift = InventoryItem.fromJson(item.toJson())
      ..quantita = quantity
      ..equipaggiata = false;
    if (sheetIndex == schedaCorrente) {
      inventario.add(gift);
    } else {
      final sheet = schedePersonaggio[sheetIndex];
      sheet['inventario'] = _updatedRawList(sheet, 'inventario')
        ..add(gift.toJson());
      if (sheet['realtimeSharedSheet'] == true) {
        sheet['realtimeDirtyLocal'] = true;
        sheet['realtimeDirtyAt'] = DateTime.now().toIso8601String();
      }
    }
    await salvaDati();
    if (mounted) {
      setState(() {
        risultato = t(
          'Aggiunti $quantity × ${item.nome} a ${nomeSchedaPersonaggio(sheetIndex)}.',
          'Added $quantity × ${item.nome} to ${nomeSchedaPersonaggio(sheetIndex)}.',
        );
        aggiungiLog(risultato);
      });
    }
    if (sheetIndex != schedaCorrente &&
        schedePersonaggio[sheetIndex]['realtimeSharedSheet'] == true &&
        (modalitaMaster || isMasterHost || realtimeIsMasterRole)) {
      await drainRealtimeDirtySheets();
    }
  }

  Widget inventoryCapacityPanelEfficient() {
    final maxPeso = pesoMassimo();
    final usato = pesoUsato();
    final rimasto = pesoRimanente();
    final ratio = maxPeso <= 0 ? 0.0 : (usato / maxPeso).clamp(0.0, 1.0);

    final pesoColor = ratio < 0.6
        ? Colors.greenAccent
        : ratio < 0.9
        ? tertiaryColor
        : Colors.redAccent;

    return gothicPanel(
      borderColor: pesoColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Capacita: Volonta Totale x 3 kg', 'Capacity: Total Will x 3 kg'),
          ),
          const SizedBox(height: 8),
          smallInfoText(
            t(
              'Oggetti, armi, armature e scudi sono uniti: puoi segnare se danneggiano, proteggono o entrambe le cose. Se equipaggiati, danno bonus a Danno, Difesa e Scudo.',
              'Items, weapons, armor and shields are unified: mark whether they damage, protect, or both. When equipped, they add Damage, Defense and Shield bonuses.',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${usato.toStringAsFixed(1)} / ${maxPeso.toStringAsFixed(1)} kg',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          Text(
            '${t('Rimanenti', 'Remaining')}: ${rimasto.toStringAsFixed(1)} kg',
            style: TextStyle(
              color: rimasto >= 0 ? Colors.greenAccent : Colors.redAccent,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton.icon(
              onPressed: inventario.isEmpty ? null : segnaSessioneInventario,
              icon: const Icon(Icons.event_available),
              label: Text(t('Segna giorno inventario', 'Mark inventory day')),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 20,
              color: pesoColor,
              backgroundColor: Colors.black45,
            ),
          ),
        ],
      ),
    );
  }

  Widget inventoryAddItemPanelEfficient({bool initiallyExpanded = false}) {
    return dropdownSection(
      title: t('Aggiungi Oggetto', 'Add Item'),
      subtitle: t(
        'Apri solo quando devi inserire qualcosa.',
        'Open only when you need to insert something.',
      ),
      icon: Icons.add_box,
      borderColor: tertiaryColor,
      sectionId: 'inventory_add_item',
      initiallyExpanded: initiallyExpanded,
      childBuilder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          campoTesto(
            label: t('Nome Oggetto', 'Item Name'),
            controller: itemNomeController,
            numero: false,
          ),
          const SizedBox(height: 12),
          inventoryFieldGrid([
            campoTesto(
              label: t('Peso kg', 'Weight kg'),
              controller: itemPesoController,
            ),
            campoTesto(
              label: t('Quantita', 'Quantity'),
              controller: itemQuantitaController,
            ),
            campoTesto(
              label: t('Putrefazione giorni', 'Rot days'),
              controller: itemPutrefazioneSessioniController,
              helper: t('0 = non marcisce', '0 = does not rot'),
            ),
          ]),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Note', 'Notes'),
            controller: itemNoteController,
            numero: false,
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Buff @ Oggetto', 'Item @ Buff'),
            controller: itemBuffController,
            numero: false,
            maxLines: 2,
            helper:
                '@HP+5 @HPTemp+Vol1/6 @Scudo+3 @ScudoOculum+5 @TiroAttacco+1',
          ),
          const SizedBox(height: 6),
          smallInfoText(
            t(
              'Questi comandi valgono solo quando l oggetto e equipaggiato.',
              'These commands count only while the item is equipped.',
            ),
          ),
          const SizedBox(height: 12),
          inventoryFieldGrid([
            inventoryModeToggle(
              label: t('Danneggia', 'Deals damage'),
              subtitle: t(
                'Arma, artiglio, focus o oggetto offensivo.',
                'Weapon, claw, focus or offensive item.',
              ),
              value: nuovoItemArma,
              icon: Icons.gavel,
              color: tertiaryColor,
              onChanged: (value) {
                setState(() {
                  nuovoItemArma = value;
                  if (!nuovoItemArma &&
                      !nuovoItemProtegge &&
                      itemBuffController.text.trim().isEmpty) {
                    nuovoItemEquipaggiato = false;
                  }
                });
                programmaSalvataggio();
              },
            ),
            inventoryModeToggle(
              label: t('Protegge', 'Protects'),
              subtitle: t(
                'Armatura, scudo, barriera o reliquia difensiva.',
                'Armor, shield, barrier or defensive relic.',
              ),
              value: nuovoItemProtegge,
              icon: Icons.shield,
              color: primaryColor,
              onChanged: (value) {
                setState(() {
                  nuovoItemProtegge = value;
                  if (!nuovoItemArma &&
                      !nuovoItemProtegge &&
                      itemBuffController.text.trim().isEmpty) {
                    nuovoItemEquipaggiato = false;
                  }
                });
                programmaSalvataggio();
              },
            ),
          ]),
          const SizedBox(height: 12),
          inventoryFieldGrid([
            campoTesto(
              label: t('Bonus Danno', 'Damage Bonus'),
              controller: itemBonusDannoController,
            ),
            campoTesto(
              label: t('Bonus Difesa', 'Defense Bonus'),
              controller: itemBonusDifesaController,
            ),
            campoTesto(
              label: t('Bonus Scudo', 'Shield Bonus'),
              controller: itemBonusScudoController,
            ),
            campoTesto(
              label: t('Bonus Scudo Oculum', 'Oculum Shield Bonus'),
              controller: itemBonusScudoOculumController,
            ),
            campoTesto(
              label: t('Grado oggetto', 'Item grade'),
              controller: itemGradoOggettoController,
            ),
            campoTesto(
              label: t('Grado richiesto', 'Required grade'),
              controller: itemGradoRichiestoController,
            ),
          ]),
          const SizedBox(height: 12),
          campoTesto(
            label: t('Tipo danno / protezione', 'Damage / protection type'),
            controller: itemElementoDannoController,
            numero: false,
            enableCommandAutocomplete: true,
            helper: t(
              'Testo libero: vale per danno, difesa elementale e colore. Premi Tab per completare un tipo noto.',
              'Free text: used for damage, elemental defense and color. Press Tab to complete a known type.',
            ),
          ),
          SwitchListTile(
            value: nuovoItemEquipaggiato,
            title: Text(t('Equipaggiata', 'Equipped')),
            subtitle: Text(
              t(
                'Serve anche per attivare i buff @ dell oggetto.',
                'Also enables this item\'s @ buffs.',
              ),
            ),
            onChanged: (value) {
              setState(() => nuovoItemEquipaggiato = value);
              programmaSalvataggio();
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: creaItem,
            style: ElevatedButton.styleFrom(
              backgroundColor: tertiaryColor,
              foregroundColor: tertiaryColor.computeLuminance() > 0.45
                  ? Colors.black
                  : Colors.white,
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(t('Aggiungi all Inventario', 'Add to Inventory')),
          ),
        ],
      ),
    );
  }

  void setInventoryItemEquipped(InventoryItem item, bool value) {
    if (!inventario.contains(item)) return;
    if (item.craftData['senkaMask'] == true) {
      setSenkaMaskManifested(item, value);
      return;
    }
    if (item.craftData['titleItem'] == true) {
      setTitleItemManifested(item, value);
      return;
    }
    if (value && weaponEquipLimitReached(item)) {
      aggiungiLog(
        'Limite armi: ${oculumWeaponLimit(leggiNumero(gradoController))}. Rimuovi prima un’arma.',
      );
      return;
    }
    setState(() {
      if (value && !canEquipInventoryItem(item)) {
        risultato = t(
          'Non puoi equipaggiare ${item.nome}: richiede Grado ${requiredItemGrade(item)}.',
          'You cannot equip ${item.nome}: requires Grade ${requiredItemGrade(item)}.',
        );
        aggiungiLog(risultato);
        return;
      }
      if (item.equipaggiata != value) {
        applicaScudoItemAttuale(item, value ? 1 : -1);
      }
      item.equipaggiata = value;
    });
    if (item.equipaggiata) {
      applyEffectCommandsFromText(item.toJson().toString(), source: item.nome);
    } else {
      removeConditionsFromSource(item.nome);
    }
    programmaSalvataggio();
  }

  Widget inventoryProtectionWearKindEditor(InventoryItem item) {
    final saved = item.craftData['wearProtectionKind'];
    return DropdownButtonFormField<String>(
      initialValue: const {'armor', 'shield'}.contains(saved) ? '$saved' : '',
      isExpanded: true,
      decoration: InputDecoration(
        labelText: t('Tipo di protezione per l’usura', 'Protection wear type'),
        helperText: t(
          'Per uno scudo già equipaggiato, il residuo legacy diventa attribuibile dal prossimo equipaggiamento.',
          'For an already equipped shield, any legacy remainder can be tracked from the next equip.',
        ),
        helperMaxLines: 2,
      ),
      items: [
        DropdownMenuItem(
          value: '',
          child: Text(t('Da catalogo', 'From catalogue')),
        ),
        DropdownMenuItem(value: 'armor', child: Text(t('Armatura', 'Armor'))),
        DropdownMenuItem(value: 'shield', child: Text(t('Scudo', 'Shield'))),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          item.craftData = {...item.craftData}..remove('wearProtectionKind');
          if (value.isNotEmpty) item.craftData['wearProtectionKind'] = value;
        });
        programmaSalvataggio();
      },
    );
  }

  Widget inventoryItemCardEfficient(int i) {
    if (i < 0 || i >= inventario.length) {
      return const SizedBox.shrink();
    }

    final item = inventario[i];
    final itemColor = item.equipaggiata ? tertiaryColor : primaryColor;
    final itemFood = item.monsterLoot['food'];
    final mealSatiety = itemFood is Map ? oculumFoodMealSatiety(itemFood) : 0;
    final totalBuff = item.buff.trim().isEmpty
        ? 0
        : parseTitleQuickCommands(
            item.buff,
          ).values.fold(0, (sum, value) => sum + value);

    Widget compactInventoryChip({
      required String label,
      required Color color,
      IconData? icon,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              cleanUiText(label),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
    }

    void deleteItem() {
      final currentIndex = inventario.indexOf(item);
      if (currentIndex < 0) return;
      setState(() {
        if (item.equipaggiata) {
          applicaScudoItemAttuale(item, -1);
        }
        aggiungiLog('Oggetto eliminato: ${item.nome}.');
        inventario.removeAt(currentIndex);
      });
      programmaSalvataggio();
    }

    void duplicateItem() {
      final currentIndex = inventario.indexOf(item);
      if (currentIndex < 0) return;
      final copy = copiaOggetto(item)
        ..nome = '${item.nome} - ${t('copia', 'copy')}'
        ..equipaggiata = false;
      if (copy.craftData[oculumLamaOrbitaId] case final Map orbita) {
        copy.craftData = {
          ...copy.craftData,
          oculumLamaOrbitaId: Map<String, dynamic>.from(orbita)
            ..remove('physicalId')
            ..remove(_lamaOrbitaCooldown),
        };
      }
      setState(() {
        inventario.insert(currentIndex + 1, copy);
        aggiungiLog('Oggetto duplicato: ${item.nome}.');
      });
      programmaSalvataggio();
    }

    void sellItemToMerchant() {
      if (!merchantIsOpen || !inventario.contains(item)) return;
      sellInventoryItemToMerchant(item);
    }

    Future<void> showLunarSymbol() async {
      final symbol = item.craftData['lunarSymbol'];
      if (!oculumIsLunarSymbolPiece(item) ||
          !inventario.contains(item) ||
          item.quantita <= 0 ||
          symbol is! Map) {
        return;
      }
      var lit = false;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: Text(item.nome),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  oculumLunarSymbolIllustration,
                  height: 140,
                  fit: BoxFit.contain,
                  semanticLabel: t(
                    'Simbolo della Luna di Vaitern',
                    'Lunar Symbol of Vaitern',
                  ),
                ),
                const SizedBox(height: 8),
                CustomPaint(
                  size: const Size(170, 120),
                  painter: _LunarSymbolPainter('${symbol['piece']}', lit: lit),
                ),
                Text(item.note),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(t('Chiudi', 'Close')),
              ),
              FilledButton(
                onPressed: () => refresh(() => lit = !lit),
                child: Text(
                  lit ? t('Spegni', 'Dim') : t('Illumina', 'Light up'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Future<void> showInventoryContextMenu(Offset position) async {
      // Loose Vitalium has no active effect. Let old sheets release the slot
      // explicitly, and recheck when the menu returns.
      bool canToggleMaterial() =>
          item.craftData['material'] != null &&
          item.craftData['material'] != 'gerin_esausto' &&
          (!_isVitaliumMaterial(item) ||
              oculumCraftWearable(item) ||
              item.craftData['active'] == true);

      final choice = await showMenu<String>(
        context: context,
        color: const Color(0xFF10121A),
        position: RelativeRect.fromLTRB(
          position.dx,
          position.dy,
          position.dx,
          position.dy,
        ),
        items: <PopupMenuEntry<String>>[
          if (oculumIsLunarSymbolPiece(item))
            PopupMenuItem<String>(
              value: 'lunar_symbol',
              child: Text(t('Mostra il simbolo', 'Show symbol')),
            ),
          if (item.craftData['recipeBook'] is Map)
            const PopupMenuItem<String>(
              value: 'read_recipe_book',
              child: Text('Leggi · sblocca ricette per il party'),
            ),
          if (item.craftData['dollCostume'] == true)
            const PopupMenuItem<String>(
              value: 'costume_jump',
              child: Text('Scatto a molla del costume'),
            ),
          if (item.craftData['mechaScraps'] == true) ...[
            const PopupMenuItem<String>(
              value: 'mecha_mechanics',
              child: Text('Costruisci mecha · Meccanica'),
            ),
            const PopupMenuItem<String>(
              value: 'mecha_crafting',
              child: Text('Costruisci mecha · Crafting −2'),
            ),
          ],
          if (item.craftData['mechaWreck'] == true)
            const PopupMenuItem<String>(
              value: 'mecha_core',
              child: Text('Distruggi rottami · 65% nucleo rotto'),
            ),
          if (item.craftData['mechaItem'] == true)
            const PopupMenuItem<String>(
              value: 'mecha_enter',
              child: Text('Entra nel mecha · Azione'),
            ),
          if (item.ability != null || item.craftData['titleItem'] == true)
            const PopupMenuItem<String>(
              value: 'equipment_forms',
              child: Text('Modifica abilità / evoluzioni oggetto'),
            ),
          if (item.craftData['titleItem'] != true &&
              oculumEquipmentCanBecomeTitle(item))
            PopupMenuItem<String>(
              value: 'convert_title',
              enabled:
                  leggiNumero(ascensionDustController) >=
                  oculumItemTitleDustCost(item.livelloOggetto),
              child: Text(
                'Trasforma in Titolo Item · ${oculumItemTitleDustCost(item.livelloOggetto)} Dust',
              ),
            ),
          if (item.craftData['summoningEmblem'] is Map)
            const PopupMenuItem<String>(
              value: 'configure_emblem',
              child: Text('Configura emblema'),
            ),
          if (item.craftData['brokenCore'] == true)
            const PopupMenuItem<String>(
              value: 'restore_pawn_core',
              child: Text('Rievoca Pawn Lv 10 · 6 kg Metallo runico'),
            ),
          if (canToggleMaterial())
            PopupMenuItem<String>(
              value: 'material_active',
              child: Text(
                item.craftData['active'] == true
                    ? 'Disattiva materiale'
                    : 'Attiva materiale',
              ),
            ),
          if (item.nome.trim().toLowerCase() == 'gerin')
            const PopupMenuItem(
              value: 'gerin',
              child: Text('Vampata di Gerin'),
            ),
          if (item.craftData['material'] == 'cristallo_oculum' ||
              item.nome.trim().toLowerCase() == 'cristallo di oculum grezzo')
            const PopupMenuItem<String>(
              value: 'revive_gerin',
              child: Text('Riattiva Gerin Esausto'),
            ),
          if (item.monsterLoot['material'] == true)
            const PopupMenuItem<String>(
              value: 'combine_monster',
              child: Text('Combina materiale del mostro'),
            ),
          if (item.monsterLoot['material'] != true &&
              item.monsterLoot['skill'] is Map)
            const PopupMenuItem<String>(
              value: 'monster_skill',
              child: Text('Skill dell’oggetto'),
            ),
          if (isMerchantConsumable(item))
            PopupMenuItem<String>(
              value: 'use',
              child: ListTile(
                leading: const Icon(Icons.bolt_outlined),
                title: Text(t('Usa', 'Use')),
              ),
            ),
          if (oculumCanInfuseEquipment(item))
            PopupMenuItem<String>(
              value: 'dust_infusion',
              child: ListTile(
                leading: const Icon(Icons.diamond_outlined),
                title: Text(
                  t('Infondi Ascension Dust', 'Infuse Ascension Dust'),
                ),
              ),
            ),
          PopupMenuItem<String>(
            value: 'equip',
            child: ListTile(
              leading: Icon(
                item.equipaggiata
                    ? Icons.remove_circle_outline
                    : Icons.check_circle_outline,
              ),
              title: Text(
                item.craftData['titleItem'] == true
                    ? item.equipaggiata
                          ? 'Disevoca · gratuito'
                          : 'Evoca · gratuito'
                    : item.equipaggiata
                    ? t('Rimuovi equipaggiamento', 'Unequip')
                    : t('Equipaggia', 'Equip'),
              ),
            ),
          ),
          if (item.craftData[oculumLamaOrbitaId] case final Map orbita)
            PopupMenuItem<String>(
              value: orbita['lost'] == true
                  ? 'recover_orbita'
                  : 'launch_orbita',
              enabled: orbita['lost'] == true
                  ? canRecoverLamaOrbita(item)
                  : canLaunchLamaOrbita(item),
              child: ListTile(
                leading: const Icon(Icons.loop),
                title: Text(
                  orbita['lost'] == true
                      ? t('Raccogli Lama Orbita', 'Pick up Orbit Blade')
                      : t('Lancia Lama Orbita', 'Launch Orbit Blade'),
                ),
              ),
            ),
          PopupMenuItem<String>(
            value: 'send',
            child: ListTile(
              leading: const Icon(Icons.send_outlined),
              title: Text(t('Copia o invia', 'Copy or send')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'duplicate',
            child: ListTile(
              leading: const Icon(Icons.copy),
              title: Text(t('Duplica', 'Duplicate')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'quantity_add',
            child: ListTile(
              leading: const Icon(Icons.add),
              title: Text(t('Aumenta quantita', 'Increase quantity')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'quantity_remove',
            enabled: item.quantita > 1,
            child: ListTile(
              leading: const Icon(Icons.remove),
              title: Text(t('Riduci quantita', 'Decrease quantity')),
            ),
          ),
          PopupMenuItem<String>(
            value: 'manual',
            child: ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: Text(t('Cerca nel manuale', 'Search in manual')),
            ),
          ),
          if (merchantIsOpen && !oculumIsLunarSymbolPiece(item))
            PopupMenuItem<String>(
              value: 'sell',
              child: ListTile(
                leading: const Icon(Icons.sell_outlined),
                title: Text(
                  '${t('Vendi al Negoziante', 'Sell to Merchant')} '
                  '(${merchantSaleValue(item)} Obser)',
                ),
              ),
            ),
          const PopupMenuDivider(),
          PopupMenuItem<String>(
            value: 'delete',
            child: ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(t('Elimina', 'Delete')),
            ),
          ),
        ],
      );
      if (!mounted || choice == null || !inventario.contains(item)) return;
      switch (choice) {
        case 'launch_orbita':
          await launchLamaOrbita(item);
          break;
        case 'recover_orbita':
          await recoverLamaOrbita(item);
          break;
        case 'lunar_symbol':
          await showLunarSymbol();
          break;
        case 'costume_jump':
          await useDollCostumeJump(item);
          break;
        case 'mecha_mechanics':
          await craftMecha(item);
          break;
        case 'mecha_crafting':
          await craftMecha(item, crafting: true);
          break;
        case 'mecha_core':
          destroyMechaWreck(item);
          break;
        case 'mecha_enter':
          await enterMecha(item);
          break;
        case 'equipment_forms':
          await editEquipmentTitleForms(item);
          break;
        case 'convert_title':
          convertInventoryItemToTitle(item);
          break;
        case 'configure_emblem':
          await editSummoningEmblem(item);
          break;
        case 'combine_monster':
          await combineMonsterMaterial(item);
          break;
        case 'gerin':
          await useGerin(item);
          break;
        case 'revive_gerin':
          reviveGerinWithOculumCrystal(item);
          break;
        case 'material_active':
          if (canToggleMaterial()) toggleAuthoredMaterial(item);
          break;
        case 'monster_skill':
          openMonsterLootSkill(item);
          break;
        case 'use':
          await useMerchantConsumable(item);
          break;
        case 'dust_infusion':
          await showInventoryDustInfusion(item);
          break;
        case 'read_recipe_book':
          await readRecipeBook(item);
          break;
        case 'restore_pawn_core':
          await restorePawnCore(item);
          break;
        case 'equip':
          setInventoryItemEquipped(item, !item.equipaggiata);
          break;
        case 'send':
          await mostraDialogCopiaOggetto(item);
          break;
        case 'duplicate':
          duplicateItem();
          break;
        case 'quantity_add':
          setState(() => item.quantita++);
          programmaSalvataggio();
          break;
        case 'quantity_remove':
          setState(() => item.quantita = max(1, item.quantita - 1));
          programmaSalvataggio();
          break;
        case 'manual':
          openManualForQuickTerm(item.nome);
          break;
        case 'sell':
          sellItemToMerchant();
          break;
        case 'delete':
          deleteItem();
          break;
      }
    }

    final card = gothicPanel(
      borderColor: tertiaryColor.withValues(alpha: 0.7),
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.fromLTRB(10, 3, 8, 3),
          childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          iconColor: itemColor,
          collapsedIconColor: itemColor,
          leading: Icon(
            item.arma && item.protegge
                ? Icons.construction
                : item.arma
                ? Icons.gavel
                : item.protegge
                ? Icons.shield
                : Icons.inventory_2,
            color: itemColor,
            size: 20,
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  item.nome.trim().isEmpty ? itemCombatLabel(item) : item.nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: itemColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                tooltip: item.equipaggiata
                    ? t('Rimuovi equipaggiamento', 'Unequip')
                    : t('Equipaggia', 'Equip'),
                onPressed: () =>
                    setInventoryItemEquipped(item, !item.equipaggiata),
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  item.equipaggiata
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: item.equipaggiata ? tertiaryColor : Colors.grey,
                ),
              ),
              IconButton(
                tooltip: t('Copia / invia Oggetto', 'Copy / send Item'),
                onPressed: () => mostraDialogCopiaOggetto(item),
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.send, color: primaryColor),
              ),
              if (isMerchantConsumable(item))
                IconButton(
                  tooltip: t('Usa', 'Use'),
                  onPressed: item.quantita > 0
                      ? () => useMerchantConsumable(item)
                      : null,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.bolt_outlined, color: tertiaryColor),
                ),
              if (oculumIsLunarSymbolPiece(item))
                IconButton(
                  tooltip: t('Mostra il simbolo', 'Show symbol'),
                  onPressed: item.quantita > 0 ? showLunarSymbol : null,
                  constraints: const BoxConstraints.tightFor(
                    width: 34,
                    height: 30,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.dark_mode_outlined, color: tertiaryColor),
                ),
              IconButton(
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                onPressed: deleteItem,
                icon: const Icon(Icons.delete, color: Colors.redAccent),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                compactInventoryChip(
                  label: item.equipaggiata
                      ? t('Equip', 'Equip')
                      : t('Non equip', 'Unequip'),
                  color: item.equipaggiata ? tertiaryColor : Colors.grey,
                  icon: item.equipaggiata
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                ),
                compactInventoryChip(
                  label:
                      '${(item.peso * item.quantita).toStringAsFixed(1)}kg x${item.quantita}',
                  color: Colors.grey.shade300,
                  icon: Icons.scale,
                ),
                if (item.arma ||
                    item.craftData['eivaWeaponId'] ==
                        oculumLamaOrbitaGauntletId)
                  compactInventoryChip(
                    label:
                        'DAN ${itemAttackBonus(item) >= 0 ? '+' : ''}${itemAttackBonus(item)}',
                    color: tertiaryColor,
                    icon: Icons.close,
                  ),
                if (item.protegge)
                  compactInventoryChip(
                    label:
                        'DIF ${itemDefenseBonus(item) >= 0 ? '+' : ''}${itemDefenseBonus(item)}',
                    color: primaryColor,
                    icon: Icons.shield_outlined,
                  ),
                if (item.protegge)
                  compactInventoryChip(
                    label:
                        'SCU ${itemShieldBonus(item) >= 0 ? '+' : ''}${itemShieldBonus(item)}',
                    color: Colors.lightBlueAccent,
                    icon: Icons.shield,
                  ),
                if (itemOculumShieldBonus(item) > 0)
                  compactInventoryChip(
                    label: 'SO +${itemOculumShieldBonus(item)}',
                    color: oculumStatFormulaColor,
                    icon: Icons.visibility,
                  ),
                if (item.craftData[oculumLamaOrbitaId] case final Map orbita)
                  compactInventoryChip(
                    label: 'Affinità ${readIntValue(orbita['affinity'])}',
                    color: tertiaryColor,
                    icon: Icons.loop,
                  )
                else if (item.arma || item.protegge)
                  compactInventoryChip(
                    label: 'LIV ${item.livelloOggetto}',
                    color: tertiaryColor,
                    icon: Icons.lock_clock_outlined,
                  ),
                if (item.gradoOggetto > 0 || item.gradoRichiesto > 0)
                  compactInventoryChip(
                    label:
                        'G ${item.gradoOggetto.clamp(0, 12)}/R ${item.gradoRichiesto.clamp(0, 12)}',
                    color: canEquipInventoryItem(item)
                        ? Colors.amberAccent
                        : Colors.redAccent,
                    icon: Icons.military_tech,
                  ),
                if (readIntValue(item.craftData['manualPriceObser']) > 0)
                  compactInventoryChip(
                    label:
                        '${readIntValue(item.craftData['manualPriceObser'])} Obser',
                    color: Colors.amberAccent,
                    icon: Icons.sell_outlined,
                  ),
                if (totalBuff != 0)
                  compactInventoryChip(
                    label: '@ ${totalBuff >= 0 ? '+' : ''}$totalBuff',
                    color: oculumStatFormulaColor,
                    icon: Icons.functions,
                  ),
                if (item.arma || item.protegge)
                  compactInventoryChip(
                    label: elementDisplayName(item.elementoDanno),
                    color: elementColor(item.elementoDanno),
                    icon: item.protegge ? Icons.shield : Icons.gavel,
                  ),
                if (item.putrefazioneSessioni > 0 || item.sessioniSegnate > 0)
                  compactInventoryChip(
                    label:
                        'PUT ${item.sessioniSegnate}/${item.putrefazioneSessioni}G',
                    color:
                        item.putrefazioneSessioni > 0 &&
                            item.sessioniSegnate < item.putrefazioneSessioni
                        ? Colors.lightGreenAccent
                        : Colors.redAccent,
                    icon: Icons.compost,
                  ),
              ],
            ),
          ),
          children: [
            Builder(
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: item.equipaggiata,
                    title: Text(t('Equipaggiata', 'Equipped')),
                    subtitle: Text(
                      t(
                        'Attiva arma/protezione e buff @ dell oggetto.',
                        'Enables weapon/protection and this item\'s @ buffs.',
                      ),
                    ),
                    onChanged: (value) => setInventoryItemEquipped(item, value),
                  ),
                  const SizedBox(height: 6),
                  if (item.protegge &&
                      (itemShieldBonus(item) > 0 ||
                          itemOculumShieldBonus(item) > 0)) ...[
                    campoModello(
                      label: t(
                        'Effetto di integrità dello Scudo',
                        'Shield integrity effect',
                      ),
                      fieldKey: ObjectKey(item),
                      initialValue: item.effettoIntegritaScudo,
                      onChanged: (value) => item.effettoIntegritaScudo = value,
                      maxLines: 2,
                      helper: t(
                        'Parser ed effetto attivi finché resta lo Scudo o lo Scudo Oculum dell oggetto. Quando viene ricaricato, il buff torna attivo.',
                        'Parser and effect stay active while this item has Shield or Oculum Shield. Recharging it activates the buff again.',
                      ),
                      showCommandHelp: true,
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (oculumCanInfuseEquipment(item))
                    inventoryDustInfusionButton(item),
                  if (item.arma || item.protegge) equipmentAbilityEditor(item),
                  campoModello(
                    label: t('Nome Oggetto', 'Item Name'),
                    initialValue: item.nome,
                    onChanged: (value) => item.nome = value,
                  ),
                  const SizedBox(height: 6),
                  if (item.arma || item.protegge)
                    OutlinedButton.icon(
                      onPressed:
                          item.gradoOggetto >= 12 ||
                              item.gradoOggetto >= leggiNumero(gradoController)
                          ? null
                          : () async {
                              final allocation = await chooseGradeStatPoints(
                                10,
                              );
                              if (allocation == null) return;
                              setState(() {
                                item.gradoOggetto++;
                                item.gradoRichiesto = max(
                                  item.gradoRichiesto,
                                  item.gradoOggetto,
                                );
                                final previous =
                                    item.craftData['gradeStatAllocation'];
                                final cumulative = previous is Map
                                    ? Map<String, int>.from(
                                        previous.map(
                                          (key, value) => MapEntry(
                                            '$key',
                                            readIntValue(value),
                                          ),
                                        ),
                                      )
                                    : <String, int>{};
                                for (final entry in allocation.entries) {
                                  cumulative[entry.key] =
                                      (cumulative[entry.key] ?? 0) +
                                      entry.value;
                                }
                                final commands = [
                                  for (final entry in cumulative.entries)
                                    if (entry.value > 0)
                                      '@${entry.key == 'volonta' ? 'Volontà' : entry.key[0].toUpperCase()}${entry.key.substring(1)}+${entry.value}',
                                ].join(' ');
                                final oldCommands =
                                    '${item.craftData['gradeStatBuffCommands'] ?? ''}';
                                if (oldCommands.isNotEmpty) {
                                  item.buff = item.buff
                                      .replaceAll(oldCommands, '')
                                      .trim();
                                }
                                item.buff = [
                                  item.buff,
                                  commands,
                                ].where((text) => text.isNotEmpty).join(' ');
                                item.craftData = {
                                  ...item.craftData,
                                  'gradeStatAllocation': cumulative,
                                  'gradeStatBuffCommands': commands,
                                };
                              });
                              programmaSalvataggio();
                            },
                      icon: const Icon(Icons.upgrade),
                      label: Text(
                        t(
                          'Aumenta grado e assegna 10 punti',
                          'Raise grade and allocate 10 points',
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  inventoryFieldGrid([
                    campoModello(
                      label: t('Peso kg', 'Weight kg'),
                      initialValue: item.peso.toString(),
                      onChanged: (value) {
                        item.peso =
                            double.tryParse(
                              value.trim().replaceAll(',', '.'),
                            ) ??
                            0;
                      },
                    ),
                    campoModello(
                      label: t('Quantita', 'Quantity'),
                      initialValue: item.quantita.toString(),
                      onChanged: (value) {
                        item.quantita = max(1, int.tryParse(value.trim()) ?? 1);
                      },
                    ),
                    if (mealSatiety > 0)
                      DropdownButtonFormField<int>(
                        initialValue: mealSatiety,
                        decoration: InputDecoration(
                          labelText: t(
                            'Sazietà per unità',
                            'Satiety per serving',
                          ),
                        ),
                        items: [
                          for (final units in {
                            2,
                            3,
                            oculumMealSatietyFull,
                            mealSatiety,
                          })
                            DropdownMenuItem(
                              value: units,
                              child: Text(mealSatietyLabel(units)),
                            ),
                        ],
                        onChanged: (units) {
                          if (units == null || itemFood is! Map) return;
                          setState(() {
                            item.monsterLoot = {
                              ...item.monsterLoot,
                              'food': {...itemFood, 'mealSatietyUnits': units},
                            };
                          });
                          programmaSalvataggio();
                        },
                      ),
                    campoModello(
                      label: t('Grado oggetto', 'Item grade'),
                      initialValue: item.gradoOggetto.toString(),
                      onChanged: (value) {
                        item.gradoOggetto = (int.tryParse(value.trim()) ?? 0)
                            .clamp(0, 12)
                            .toInt();
                      },
                    ),
                    campoModello(
                      label: t('Grado richiesto', 'Required grade'),
                      initialValue: item.gradoRichiesto.toString(),
                      onChanged: (value) {
                        item.gradoRichiesto = (int.tryParse(value.trim()) ?? 0)
                            .clamp(0, 12)
                            .toInt();
                      },
                    ),
                    campoModello(
                      label: t('Putrefazione giorni', 'Rot days'),
                      initialValue: item.putrefazioneSessioni.toString(),
                      onChanged: (value) {
                        final previous = item.putrefazioneSessioni;
                        item.putrefazioneSessioni = max(
                          0,
                          int.tryParse(value.trim()) ?? 0,
                        );
                        if (item.putrefazioneSessioni > 0 &&
                            (item.putrefazioneGiornoInizio <= 0 ||
                                previous == 0)) {
                          item.putrefazioneGiornoInizio = oculumCurrentDay();
                          item.sessioniSegnate = 0;
                        }
                      },
                    ),
                  ]),
                  const SizedBox(height: 6),
                  inventoryFieldGrid([
                    inventoryModeToggle(
                      label: t('Danneggia', 'Deals damage'),
                      subtitle: t(
                        'Conta come arma o fonte offensiva.',
                        'Counts as a weapon or offensive source.',
                      ),
                      value: item.arma,
                      icon: Icons.gavel,
                      color: tertiaryColor,
                      onChanged: (value) {
                        setState(
                          () => editInfusedInventoryRole(item, () {
                            item.arma = value;
                            if (!item.arma &&
                                !item.protegge &&
                                item.buff.trim().isEmpty) {
                              item.equipaggiata = false;
                            }
                          }),
                        );
                        programmaSalvataggio();
                      },
                    ),
                    inventoryModeToggle(
                      label: t('Protegge', 'Protects'),
                      subtitle: t(
                        'Conta come armatura, scudo o barriera.',
                        'Counts as armor, shield or barrier.',
                      ),
                      value: item.protegge,
                      icon: Icons.shield,
                      color: primaryColor,
                      onChanged: (value) {
                        setState(
                          () => editInfusedInventoryRole(item, () {
                            final wasProtecting = item.protegge;
                            if (item.equipaggiata && wasProtecting && !value) {
                              applicaScudoItemAttuale(item, -1);
                            }
                            item.protegge = value;
                            if (item.equipaggiata && !wasProtecting && value) {
                              applicaScudoItemAttuale(item, 1);
                            }
                            if (!item.arma &&
                                !item.protegge &&
                                item.buff.trim().isEmpty) {
                              item.equipaggiata = false;
                            }
                          }),
                        );
                        programmaSalvataggio();
                      },
                    ),
                  ]),
                  if (item.protegge && oculumEquipmentCanWear(item))
                    inventoryProtectionWearKindEditor(item),
                  const SizedBox(height: 6),
                  inventoryFieldGrid([
                    campoModello(
                      label: t('Bonus Danno', 'Damage Bonus'),
                      initialValue: item.bonusDanno.toString(),
                      onChanged: (value) {
                        item.bonusDanno = int.tryParse(value.trim()) ?? 0;
                      },
                      liveRefresh: true,
                    ),
                    campoModello(
                      label: t('Bonus Difesa', 'Defense Bonus'),
                      initialValue: item.bonusDifesa.toString(),
                      onChanged: (value) {
                        item.bonusDifesa = int.tryParse(value.trim()) ?? 0;
                      },
                      liveRefresh: true,
                    ),
                    campoModello(
                      label: t('Bonus Scudo', 'Shield Bonus'),
                      initialValue: item.bonusScudo.toString(),
                      onChanged: (value) {
                        changeInventoryItemShieldBonus(
                          item,
                          int.tryParse(value.trim()) ?? 0,
                        );
                      },
                      liveRefresh: true,
                    ),
                    campoModello(
                      label: t('Bonus Scudo Oculum', 'Oculum Shield Bonus'),
                      initialValue: item.bonusScudoOculum.toString(),
                      onChanged: (value) {
                        final nuovo = max(0, int.tryParse(value.trim()) ?? 0);
                        changeInventoryOculumShieldCapacity(
                          item,
                          () => item.bonusScudoOculum = nuovo,
                        );
                      },
                      liveRefresh: true,
                    ),
                  ]),
                  const SizedBox(height: 6),
                  campoModello(
                    label: t(
                      'Tipo danno / protezione',
                      'Damage / protection type',
                    ),
                    initialValue: item.elementoDanno,
                    helper: t(
                      'Libero: vale per danno e difesa elementale, e puoi colorarlo dalle Impostazioni.',
                      'Free: used for damage and elemental defense, and can be colored from Settings.',
                    ),
                    onChanged: (value) => item.elementoDanno =
                        value.trim().isEmpty ? 'Fisico' : value.trim(),
                    liveRefresh: true,
                  ),
                  const SizedBox(height: 6),
                  campoModello(
                    label: t('Buff @ Oggetto', 'Item @ Buff'),
                    initialValue: item.buff,
                    onChanged: (value) => item.buff = value,
                    maxLines: 2,
                    helper:
                        '@HP+5 @HPTemp+Vol1/6 @Scudo+3 @ScudoOculum+5 @TiroAttacco+1',
                    liveRefresh: true,
                  ),
                  const SizedBox(height: 6),
                  campoModello(
                    label: t('Note', 'Notes'),
                    initialValue: item.note,
                    onChanged: (value) => item.note = value,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (details) =>
          showInventoryContextMenu(details.globalPosition),
      onLongPressStart: (details) =>
          showInventoryContextMenu(details.globalPosition),
      child: card,
    );
  }

  Widget inventoryPage() {
    final maxPeso = pesoMassimo();
    final usato = pesoUsato();
    final rimasto = pesoRimanente();
    final ratio = maxPeso <= 0 ? 0.0 : (usato / maxPeso).clamp(0.0, 1.0);

    Color pesoColor;
    if (ratio < 0.6) {
      pesoColor = Colors.greenAccent;
    } else if (ratio < 0.9) {
      pesoColor = tertiaryColor;
    } else {
      pesoColor = Colors.redAccent;
    }

    return responsivePageList(
      pageKey: 'inventory',
      maxColumns: 2,
      minColumnWidth: 360,
      fullWidthIndexes: const <int>{0},
      children: [
        functionAnchor(
          'inventory_root',
          sectionTitle(t('Inventario', 'Inventory')),
        ),
        inventoryQuickDropdownPanel(),
        gothicPanel(
          borderColor: pesoColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  'Capacità: Volontà Totale × 3 kg',
                  'Capacity: Total Will × 3 kg',
                ),
              ),
              willKingdomPanel(),
              const SizedBox(height: 8),
              smallInfoText(
                t(
                  'Oggetti, armi, armature e scudi sono uniti: puoi segnare se danneggiano, proteggono o entrambe le cose. Se equipaggiati, danno bonus a Danno, Difesa e Scudo.',
                  'Items, weapons, armor and shields are unified: mark whether they damage, protect, or both. When equipped, they add Damage, Defense and Shield bonuses.',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${usato.toStringAsFixed(1)} / ${maxPeso.toStringAsFixed(1)} kg',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${t('Rimanenti', 'Remaining')}: ${rimasto.toStringAsFixed(1)} kg',
                style: TextStyle(
                  color: rimasto >= 0 ? Colors.greenAccent : Colors.redAccent,
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  onPressed: inventario.isEmpty
                      ? null
                      : segnaSessioneInventario,
                  icon: const Icon(Icons.event_available),
                  label: Text(
                    t('Segna giorno inventario', 'Mark inventory day'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 20,
                  color: pesoColor,
                  backgroundColor: Colors.black45,
                ),
              ),
            ],
          ),
        ),
        gothicPanel(
          borderColor: tertiaryColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Aggiungi Oggetto', 'Add Item'),
                style: TextStyle(
                  color: tertiaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Nome Oggetto', 'Item Name'),
                controller: itemNomeController,
                numero: false,
              ),
              const SizedBox(height: 12),
              inventoryFieldGrid([
                campoTesto(
                  label: t('Peso kg', 'Weight kg'),
                  controller: itemPesoController,
                ),
                campoTesto(
                  label: t('Quantità', 'Quantity'),
                  controller: itemQuantitaController,
                ),
                campoTesto(
                  label: t('Putrefazione giorni', 'Rot days'),
                  controller: itemPutrefazioneSessioniController,
                  helper: t('0 = non marcisce', '0 = does not rot'),
                ),
              ]),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Note', 'Notes'),
                controller: itemNoteController,
                numero: false,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Buff @ Oggetto', 'Item @ Buff'),
                controller: itemBuffController,
                numero: false,
                maxLines: 2,
                helper:
                    '@HP+5 @HPTemp+Vol1/6 @Scudo+3 @ScudoOculum+5 @TiroAttacco+1',
              ),
              const SizedBox(height: 6),
              smallInfoText(
                t(
                  'Questi comandi valgono solo quando l\'oggetto e equipaggiato.',
                  'These commands count only while the item is equipped.',
                ),
              ),
              const SizedBox(height: 12),
              inventoryFieldGrid([
                inventoryModeToggle(
                  label: t('Danneggia', 'Deals damage'),
                  subtitle: t(
                    'Arma, artiglio, focus o oggetto offensivo.',
                    'Weapon, claw, focus or offensive item.',
                  ),
                  value: nuovoItemArma,
                  icon: Icons.gavel,
                  color: tertiaryColor,
                  onChanged: (value) {
                    setState(() {
                      nuovoItemArma = value;
                      if (!nuovoItemArma &&
                          !nuovoItemProtegge &&
                          itemBuffController.text.trim().isEmpty) {
                        nuovoItemEquipaggiato = false;
                      }
                    });
                    programmaSalvataggio();
                  },
                ),
                inventoryModeToggle(
                  label: t('Protegge', 'Protects'),
                  subtitle: t(
                    'Armatura, scudo, barriera o reliquia difensiva.',
                    'Armor, shield, barrier or defensive relic.',
                  ),
                  value: nuovoItemProtegge,
                  icon: Icons.shield,
                  color: primaryColor,
                  onChanged: (value) {
                    setState(() {
                      nuovoItemProtegge = value;
                      if (!nuovoItemArma &&
                          !nuovoItemProtegge &&
                          itemBuffController.text.trim().isEmpty) {
                        nuovoItemEquipaggiato = false;
                      }
                    });
                    programmaSalvataggio();
                  },
                ),
              ]),
              const SizedBox(height: 12),
              inventoryFieldGrid([
                campoTesto(
                  label: t('Bonus Danno', 'Damage Bonus'),
                  controller: itemBonusDannoController,
                ),
                campoTesto(
                  label: t('Bonus Difesa', 'Defense Bonus'),
                  controller: itemBonusDifesaController,
                ),
                campoTesto(
                  label: t('Bonus Scudo', 'Shield Bonus'),
                  controller: itemBonusScudoController,
                ),
                campoTesto(
                  label: t('Bonus Scudo Oculum', 'Oculum Shield Bonus'),
                  controller: itemBonusScudoOculumController,
                ),
                campoTesto(
                  label: t('Grado oggetto', 'Item grade'),
                  controller: itemGradoOggettoController,
                ),
                campoTesto(
                  label: t('Grado richiesto', 'Required grade'),
                  controller: itemGradoRichiestoController,
                ),
              ]),
              const SizedBox(height: 12),
              campoTesto(
                label: t('Tipo danno / protezione', 'Damage / protection type'),
                controller: itemElementoDannoController,
                numero: false,
                enableCommandAutocomplete: true,
                helper: t(
                  'Testo libero: vale per danno, difesa elementale e colore. Premi Tab per completare un tipo noto.',
                  'Free text: used for damage, elemental defense and color. Press Tab to complete a known type.',
                ),
              ),
              SwitchListTile(
                value: nuovoItemEquipaggiato,
                title: Text(t('Equipaggiata', 'Equipped')),
                subtitle: Text(
                  t(
                    'Serve anche per attivare i buff @ dell\'oggetto.',
                    'Also enables this item\'s @ buffs.',
                  ),
                ),
                onChanged: (value) {
                  setState(() => nuovoItemEquipaggiato = value);
                  programmaSalvataggio();
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: creaItem,
                style: ElevatedButton.styleFrom(
                  backgroundColor: tertiaryColor,
                  foregroundColor: tertiaryColor.computeLuminance() > 0.45
                      ? Colors.black
                      : Colors.white,
                  minimumSize: const Size.fromHeight(50),
                ),
                child: Text(t('Aggiungi all’Inventario', 'Add to Inventory')),
              ),
            ],
          ),
        ),
        for (int i = 0; i < inventario.length; i++)
          gothicPanel(
            borderColor: tertiaryColor.withValues(alpha: 0.7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        itemCombatLabel(inventario[i]),
                        style: TextStyle(
                          color: inventario[i].equipaggiata
                              ? tertiaryColor
                              : primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: t('Copia / invia Oggetto', 'Copy / send Item'),
                      onPressed: () => mostraDialogCopiaOggetto(inventario[i]),
                      icon: Icon(Icons.send, color: primaryColor),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          if (inventario[i].equipaggiata) {
                            applicaScudoItemAttuale(inventario[i], -1);
                          }
                          aggiungiLog(
                            'Oggetto eliminato: ${inventario[i].nome}.',
                          );
                          inventario.removeAt(i);
                        });
                        programmaSalvataggio();
                      },
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (inventario[i].arma ||
                        inventario[i].craftData['eivaWeaponId'] ==
                            oculumLamaOrbitaGauntletId)
                      statChip('DMG', itemAttackBonus(inventario[i])),
                    if (inventario[i].protegge)
                      statChip('DIF', itemDefenseBonus(inventario[i])),
                    if (inventario[i].protegge)
                      statChip('SCU', itemShieldBonus(inventario[i])),
                    if (itemOculumShieldBonus(inventario[i]) > 0)
                      statChip('SO', itemOculumShieldBonus(inventario[i])),
                    if (oculumCanInfuseEquipment(inventario[i]))
                      inventoryDustInfusionButton(inventario[i]),
                    if (inventario[i].craftData[oculumLamaOrbitaId]
                        case final Map orbita)
                      ActionChip(
                        avatar: const Icon(Icons.loop, size: 16),
                        label: Text(
                          orbita['lost'] == true
                              ? t('Lama a terra', 'Dropped Blade')
                              : lamaOrbitaInFlight(inventario[i])
                              ? t('Lama in volo', 'Blade in flight')
                              : 'Affinità ${readIntValue(orbita['affinity'])}',
                        ),
                        backgroundColor: tertiaryColor.withValues(alpha: .16),
                        onPressed: canRecoverLamaOrbita(inventario[i])
                            ? () => recoverLamaOrbita(inventario[i])
                            : canLaunchLamaOrbita(inventario[i])
                            ? () => launchLamaOrbita(inventario[i])
                            : null,
                      ),
                    if (lamaOrbitaCooldownRemaining(inventario[i]) > 0)
                      Chip(
                        avatar: const Icon(Icons.hourglass_bottom, size: 16),
                        label: Text(
                          '${t('Ricarica', 'Cooldown')} '
                          '${lamaOrbitaCooldownRemaining(inventario[i])}',
                        ),
                      ),
                    if (inventario[i].craftData[oculumLamaOrbitaId] is! Map &&
                        (inventario[i].arma || inventario[i].protegge))
                      Chip(
                        avatar: const Icon(Icons.lock_clock_outlined, size: 16),
                        label: Text('Livello ${inventario[i].livelloOggetto}'),
                        backgroundColor: tertiaryColor.withValues(alpha: .16),
                      ),
                    if (inventario[i].gradoOggetto > 0 ||
                        inventario[i].gradoRichiesto > 0)
                      Chip(
                        avatar: const Icon(Icons.military_tech, size: 16),
                        label: Text(
                          'G ${inventario[i].gradoOggetto.clamp(0, 12)}/R ${inventario[i].gradoRichiesto.clamp(0, 12)}',
                        ),
                        backgroundColor:
                            (canEquipInventoryItem(inventario[i])
                                    ? Colors.amberAccent
                                    : Colors.redAccent)
                                .withValues(alpha: 0.18),
                      ),
                    if (inventario[i].buff.trim().isNotEmpty)
                      statChip(
                        '@',
                        parseTitleQuickCommands(
                          inventario[i].buff,
                        ).values.fold(0, (sum, value) => sum + value),
                      ),
                    if (inventario[i].arma || inventario[i].protegge)
                      Chip(
                        label: Text(
                          elementDisplayName(inventario[i].elementoDanno),
                        ),
                        avatar: Icon(
                          inventario[i].protegge ? Icons.shield : Icons.gavel,
                          size: 16,
                        ),
                        backgroundColor: elementColor(
                          inventario[i].elementoDanno,
                        ).withValues(alpha: 0.18),
                        side: BorderSide(
                          color: elementColor(inventario[i].elementoDanno),
                        ),
                        labelStyle: TextStyle(
                          color: elementColor(inventario[i].elementoDanno),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    if (inventario[i].putrefazioneSessioni > 0 ||
                        inventario[i].sessioniSegnate > 0)
                      Chip(
                        avatar: const Icon(Icons.compost, size: 16),
                        label: Text(
                          'PUT ${inventario[i].sessioniSegnate}/${inventario[i].putrefazioneSessioni}G',
                        ),
                        backgroundColor:
                            (inventario[i].putrefazioneSessioni > 0 &&
                                        inventario[i].sessioniSegnate <
                                            inventario[i].putrefazioneSessioni
                                    ? Colors.lightGreenAccent
                                    : Colors.redAccent)
                                .withValues(alpha: 0.18),
                      ),
                  ],
                ),
                if (inventario[i].arma || inventario[i].protegge)
                  const SizedBox(height: 8),

                campoModello(
                  label: t('Nome Oggetto', 'Item Name'),
                  initialValue: inventario[i].nome,
                  onChanged: (value) => inventario[i].nome = value,
                ),

                const SizedBox(height: 8),

                inventoryFieldGrid([
                  campoModello(
                    label: t('Peso kg', 'Weight kg'),
                    initialValue: inventario[i].peso.toString(),
                    onChanged: (value) {
                      inventario[i].peso =
                          double.tryParse(value.trim().replaceAll(',', '.')) ??
                          0;
                    },
                  ),
                  campoModello(
                    label: t('Quantità', 'Quantity'),
                    initialValue: inventario[i].quantita.toString(),
                    onChanged: (value) {
                      inventario[i].quantita = max(
                        1,
                        int.tryParse(value.trim()) ?? 1,
                      );
                    },
                  ),
                  if (inventario[i].craftData[oculumLamaOrbitaId]
                      case final Map orbita)
                    campoModello(
                      label: t('Affinità', 'Affinity'),
                      initialValue: '${readIntValue(orbita['affinity'])}',
                      onChanged: (text) {
                        final affinity = int.tryParse(text.trim());
                        if (affinity == null) return;
                        final item = inventario[i];
                        item.craftData = {
                          ...item.craftData,
                          oculumLamaOrbitaId: {
                            ...?item.craftData[oculumLamaOrbitaId] as Map?,
                            'affinity': min(
                              affinity,
                              oculumLamaOrbitaMaximumAffinity,
                            ),
                          },
                        };
                        invalidateDerivedDataCaches();
                        programmaSalvataggio();
                      },
                    )
                  else
                    campoModello(
                      label: 'Livello oggetto',
                      initialValue: '${inventario[i].livelloOggetto}',
                      onChanged: (v) {
                        final item = inventario[i];
                        changeInventoryOculumShieldCapacity(
                          item,
                          () => item.livelloOggetto = (int.tryParse(v) ?? 0)
                              .clamp(0, 10000),
                          chargeNewCapacity: false,
                        );
                        invalidateDerivedDataCaches();
                        programmaSalvataggio();
                      },
                    ),
                  if (inventario[i].craftData[oculumLamaOrbitaId] is Map)
                    campoModello(
                      label: t('Ricarica · turni', 'Cooldown · turns'),
                      initialValue:
                          '${lamaOrbitaCooldownDuration(inventario[i])}',
                      onChanged: (text) {
                        final turns = int.tryParse(text.trim());
                        if (turns == null) return;
                        setLamaOrbitaCooldownDuration(inventario[i], turns);
                      },
                    ),
                  if (inventario[i].craftData['powerScanner'] == true)
                    campoModello(
                      label: 'Rilevatore · utilizzi rimanenti',
                      initialValue:
                          '${readIntValue(inventario[i].craftData['scannerUses'])}',
                      onChanged: (value) {
                        inventario[i].craftData = {
                          ...inventario[i].craftData,
                          'scannerUses': max(0, int.tryParse(value) ?? 0),
                        };
                        programmaSalvataggio();
                      },
                    ),
                  campoModello(
                    label: inventario[i].craftData['clothing'] == true
                        ? 'Livelli per +1 (vestito)'
                        : 'Punti statistica per livello (1–3)',
                    initialValue:
                        '${inventario[i].craftData['clothing'] == true ? readIntValue(inventario[i].craftData['growthEvery'], fallback: 3) : inventario[i].puntiStatPerLivello}',
                    onChanged: (v) {
                      if (inventario[i].craftData['clothing'] == true) {
                        inventario[i].craftData['growthEvery'] =
                            (int.tryParse(v) ?? 3).clamp(1, 10000);
                      } else {
                        inventario[i].puntiStatPerLivello =
                            (int.tryParse(v) ?? 1).clamp(1, 3);
                      }
                      invalidateDerivedDataCaches();
                      programmaSalvataggio();
                    },
                  ),
                  if (oculumEquipmentShieldBreakEffects(inventario[i])
                      case final effects
                      when effects.isNotEmpty ||
                          inventario[i].craftData['cyberPostea'] == true) ...[
                    for (final (effectIndex, effect) in (effects.isEmpty
                            ? <Map<String, dynamic>>[{}]
                            : effects)
                        .indexed) ...[
                      if (effects.length > 1)
                        Text('Rottura Scudo · effetto ${effectIndex + 1}'),
                      for (final field in [
                        if ((effect['usesPosteaBreakChance'] ??
                                inventario[i].craftData['cyberPostea']) ==
                            true)
                          ('chancePercent', 'Probabilità buff alla rottura (%)', '99'),
                        ('duration', 'Durata buff (turni)', '6'),
                        ('buffValue', 'Valore buff alla rottura', '1'),
                        ('buffTarget', 'Destinazione buff (piu_usato = sottotratto più usato)', ''),
                        ('condition', 'Condizione positiva alla rottura (ID)', ''),
                        ('element', 'Elemento resistenza alla rottura', ''),
                        ('resistance', 'Resistenza alla rottura', ''),
                      ])
                        campoModello(
                          label: effects.length < 2
                              ? field.$2
                              : '${field.$2} · ${effectIndex + 1}',
                          initialValue: '${effect[field.$1] ?? field.$3}',
                          onChanged: (v) {
                            final target = inventario[i];
                            final current =
                                oculumEquipmentShieldBreakEffects(target);
                            if (current.isEmpty && effectIndex == 0) {
                              current.add({});
                            }
                            if (effectIndex >= current.length) return;
                            current[effectIndex] = {
                              ...current[effectIndex],
                              field.$1: const {
                                'chancePercent', 'duration', 'buffValue',
                              }.contains(field.$1)
                                  ? int.tryParse(v) ?? 0
                                  : v.trim(),
                            };
                            _setEquipmentShieldBreakEffects(target, current);
                            programmaSalvataggio();
                          },
                        ),
                    ],
                  ],
                  if (inventario[i].craftData['silkResistances'] is Map)
                    for (final element
                        in (inventario[i].craftData['silkResistances'] as Map)
                            .keys
                            .toList())
                      campoModello(
                        label: 'Resistenza tessuto · $element (%)',
                        initialValue:
                            '${(inventario[i].craftData['silkResistances'] as Map)[element]}',
                        onChanged: (v) {
                          final amount = int.tryParse(v);
                          if (amount == null) return;
                          inventario[i].craftData = {
                            ...inventario[i].craftData,
                            'silkResistances': {
                              ...inventario[i].craftData['silkResistances']
                                  as Map,
                              element: amount.clamp(0, 90),
                            },
                          };
                          invalidateDerivedDataCaches();
                          programmaSalvataggio();
                        },
                      ),
                  if (inventario[i].craftData['clothing'] == true)
                    campoModello(
                      label:
                          'Statistica o sottotratto del vestito (es. materia, riflessi)',
                      initialValue: inventario[i].statCrescita,
                      onChanged: (value) {
                        inventario[i].statCrescita = value.trim().toLowerCase();
                        invalidateDerivedDataCaches();
                        programmaSalvataggio();
                      },
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue:
                          const {
                            'resilienza',
                            'volonta',
                            'materia',
                            'oculum',
                          }.contains(inventario[i].statCrescita)
                          ? inventario[i].statCrescita
                          : '',
                      decoration: const InputDecoration(
                        labelText: 'Statistica che cresce con il livello',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: '',
                          child: Text(
                            'Automatico · arma Volontà, protezione Materia',
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'resilienza',
                          child: Text('Resilienza'),
                        ),
                        DropdownMenuItem(
                          value: 'volonta',
                          child: Text('Volontà'),
                        ),
                        DropdownMenuItem(
                          value: 'materia',
                          child: Text('Materia'),
                        ),
                        DropdownMenuItem(
                          value: 'oculum',
                          child: Text('Oculum'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          inventario[i].statCrescita = v;
                          invalidateDerivedDataCaches();
                          programmaSalvataggio();
                        }
                      },
                    ),
                  campoModello(
                    label: t('Grado oggetto', 'Item grade'),
                    initialValue: inventario[i].gradoOggetto.toString(),
                    onChanged: (value) {
                      inventario[i].gradoOggetto =
                          (int.tryParse(value.trim()) ?? 0)
                              .clamp(0, 12)
                              .toInt();
                    },
                  ),
                  campoModello(
                    label: t('Grado richiesto', 'Required grade'),
                    initialValue: inventario[i].gradoRichiesto.toString(),
                    onChanged: (value) {
                      inventario[i].gradoRichiesto =
                          (int.tryParse(value.trim()) ?? 0)
                              .clamp(0, 12)
                              .toInt();
                    },
                  ),
                  campoModello(
                    label: t('Putrefazione giorni', 'Rot days'),
                    initialValue: inventario[i].putrefazioneSessioni.toString(),
                    onChanged: (value) {
                      final previous = inventario[i].putrefazioneSessioni;
                      inventario[i].putrefazioneSessioni = max(
                        0,
                        int.tryParse(value.trim()) ?? 0,
                      );
                      if (inventario[i].putrefazioneSessioni > 0 &&
                          (inventario[i].putrefazioneGiornoInizio <= 0 ||
                              previous == 0)) {
                        inventario[i].putrefazioneGiornoInizio =
                            oculumCurrentDay();
                        inventario[i].sessioniSegnate = 0;
                      }
                    },
                  ),
                ]),

                const SizedBox(height: 8),

                campoModello(
                  label: t('Buff @ Oggetto', 'Item @ Buff'),
                  initialValue: inventario[i].buff,
                  onChanged: (value) => inventario[i].buff = value,
                  maxLines: 2,
                  helper:
                      '@HP+5 @HPTemp+Vol1/6 @Scudo+3 @ScudoOculum+5 @TiroAttacco+1',
                ),

                const SizedBox(height: 8),

                inventoryFieldGrid([
                  campoModello(
                    label: t('Bonus Danno', 'Damage Bonus'),
                    initialValue: inventario[i].bonusDanno.toString(),
                    onChanged: (value) {
                      inventario[i].bonusDanno =
                          int.tryParse(value.trim()) ?? 0;
                    },
                  ),
                  campoModello(
                    label: t('Bonus Difesa', 'Defense Bonus'),
                    initialValue: inventario[i].bonusDifesa.toString(),
                    onChanged: (value) {
                      inventario[i].bonusDifesa =
                          int.tryParse(value.trim()) ?? 0;
                    },
                  ),
                  campoModello(
                    label: t('Bonus Scudo', 'Shield Bonus'),
                    initialValue: inventario[i].bonusScudo.toString(),
                    onChanged: (value) {
                      changeInventoryItemShieldBonus(
                        inventario[i],
                        int.tryParse(value.trim()) ?? 0,
                      );
                    },
                  ),
                  campoModello(
                    label: t('Bonus Scudo Oculum', 'Oculum Shield Bonus'),
                    initialValue: inventario[i].bonusScudoOculum.toString(),
                    onChanged: (value) {
                      final item = inventario[i];
                      final nuovo = max(0, int.tryParse(value.trim()) ?? 0);
                      changeInventoryOculumShieldCapacity(
                        item,
                        () => item.bonusScudoOculum = nuovo,
                      );
                    },
                  ),
                ]),

                const SizedBox(height: 8),

                campoModello(
                  label: t(
                    'Tipo danno / protezione',
                    'Damage / protection type',
                  ),
                  initialValue: inventario[i].elementoDanno,
                  helper: t(
                    'Libero: vale per danno e difesa elementale, e puoi colorarlo dalle Impostazioni.',
                    'Free: used for damage and elemental defense, and can be colored from Settings.',
                  ),
                  onChanged: (value) => inventario[i].elementoDanno =
                      value.trim().isEmpty ? 'Fisico' : value.trim(),
                ),

                const SizedBox(height: 8),

                inventoryFieldGrid([
                  inventoryModeToggle(
                    label: t('Danneggia', 'Deals damage'),
                    subtitle: t(
                      'Conta come arma o fonte offensiva.',
                      'Counts as a weapon or offensive source.',
                    ),
                    value: inventario[i].arma,
                    icon: Icons.gavel,
                    color: tertiaryColor,
                    onChanged: (value) {
                      setState(
                        () => editInfusedInventoryRole(inventario[i], () {
                          inventario[i].arma = value;
                          if (!inventario[i].arma &&
                              !inventario[i].protegge &&
                              inventario[i].buff.trim().isEmpty) {
                            inventario[i].equipaggiata = false;
                          }
                        }),
                      );
                      programmaSalvataggio();
                    },
                  ),
                  inventoryModeToggle(
                    label: t('Protegge', 'Protects'),
                    subtitle: t(
                      'Conta come armatura, scudo o barriera.',
                      'Counts as armor, shield or barrier.',
                    ),
                    value: inventario[i].protegge,
                    icon: Icons.shield,
                    color: primaryColor,
                    onChanged: (value) {
                      setState(
                        () => editInfusedInventoryRole(inventario[i], () {
                          final wasProtecting = inventario[i].protegge;
                          if (inventario[i].equipaggiata &&
                              wasProtecting &&
                              !value) {
                            applicaScudoItemAttuale(inventario[i], -1);
                          }
                          inventario[i].protegge = value;
                          if (inventario[i].equipaggiata &&
                              !wasProtecting &&
                              value) {
                            applicaScudoItemAttuale(inventario[i], 1);
                          }
                          if (!inventario[i].arma &&
                              !inventario[i].protegge &&
                              inventario[i].buff.trim().isEmpty) {
                            inventario[i].equipaggiata = false;
                          }
                        }),
                      );
                      programmaSalvataggio();
                    },
                  ),
                ]),

                if (inventario[i].protegge &&
                    oculumEquipmentCanWear(inventario[i]))
                  inventoryProtectionWearKindEditor(inventario[i]),
                SwitchListTile(
                  value: inventario[i].equipaggiata,
                  title: Text(
                    inventario[i].craftData['titleItem'] == true
                        ? 'Evocata · nessuna Azione o Reazione'
                        : t('Equipaggiata', 'Equipped'),
                  ),
                  subtitle: Text(
                    t(
                      'Attiva arma/protezione e buff @ dell\'oggetto.',
                      'Enables weapon/protection and this item\'s @ buffs.',
                    ),
                  ),
                  onChanged: (value) {
                    if (inventario[i].craftData['senkaMask'] == true) {
                      setSenkaMaskManifested(inventario[i], value);
                      return;
                    }
                    if (inventario[i].craftData['titleItem'] == true) {
                      setTitleItemManifested(inventario[i], value);
                      return;
                    }
                    if (value && weaponEquipLimitReached(inventario[i])) {
                      aggiungiLog(
                        'Limite armi: ${oculumWeaponLimit(leggiNumero(gradoController))}. Rimuovi prima un’arma.',
                      );
                      return;
                    }
                    setState(() {
                      if (value && !canEquipInventoryItem(inventario[i])) {
                        risultato = t(
                          'Non puoi equipaggiare ${inventario[i].nome}: richiede Grado ${requiredItemGrade(inventario[i])}.',
                          'You cannot equip ${inventario[i].nome}: requires Grade ${requiredItemGrade(inventario[i])}.',
                        );
                        aggiungiLog(risultato);
                        return;
                      }
                      if (inventario[i].equipaggiata != value) {
                        applicaScudoItemAttuale(inventario[i], value ? 1 : -1);
                      }
                      inventario[i].equipaggiata = value;
                    });
                    programmaSalvataggio();
                  },
                ),

                campoModello(
                  label: t('Note', 'Notes'),
                  initialValue: inventario[i].note,
                  onChanged: (value) => inventario[i].note = value,
                  maxLines: 3,
                ),
              ],
            ),
          ),
      ],
    );
  }

  // =====================================================
}
