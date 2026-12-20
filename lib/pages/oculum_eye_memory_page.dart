import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/oculum_diary_memory.dart';
import '../services/oculum_diary_roles.dart';
import '../widgets/oculum_memory_eye.dart';
import '../widgets/oculum_story_branches.dart';
export 'oculum_memory_notes_page.dart';

class OculumEyeMemoryPage extends StatefulWidget {
  const OculumEyeMemoryPage({
    super.key,
    required this.memory,
    required this.author,
    this.ownerTotalPower = 0,
    this.english = false,
    this.onRoleChanged,
    this.onRoleChangedWithNote,
    this.roleHistory,
    this.onNameChanged,
    this.onShareKnowledge,
    this.nameHistory,
    this.knowledgeChanges,
    this.onHighlights,
    this.canView,
    this.eyeRole,
    this.personalEye,
    this.onEyeChanged,
    this.statusOf,
    this.statusHistory,
    this.onStatusChanged,
  });
  final DiaryMemory memory;
  final String author;
  final int ownerTotalPower;
  final bool english;
  final String Function(DiaryEntity entity)? statusOf;
  final List<Map<String, dynamic>> Function(DiaryEntity entity)? statusHistory;
  final Future<void> Function(DiaryEntity entity, String status)?
  onStatusChanged;
  final Future<void> Function(DiaryEntity entity, String role)? onRoleChanged;
  final Future<void> Function(DiaryEntity entity, String role, String note)?
  onRoleChangedWithNote;
  final List<Map<String, dynamic>> Function(DiaryEntity entity)? roleHistory;
  final Future<void> Function(DiaryEntity entity, String name)? onNameChanged;
  final Future<void> Function(DiaryEntity entity)? onShareKnowledge;
  final List<Map<String, dynamic>> Function(DiaryEntity entity)? nameHistory;
  final Listenable? knowledgeChanges;
  final VoidCallback? onHighlights;
  final bool Function()? canView;
  final String Function(DiaryEntity entity)? eyeRole;
  final String? Function(DiaryEntity entity)? personalEye;
  final Future<void> Function(DiaryEntity entity, String? eyeRole)?
  onEyeChanged;
  @override
  State<OculumEyeMemoryPage> createState() => _OculumEyeMemoryPageState();
}

class _OculumEyeMemoryPageState extends State<OculumEyeMemoryPage> {
  String? selected;
  String query = '', kind = 'all';
  int page = 0;
  int timelineLimit = 60;
  List<DiaryEntity>? _matchingEntities;
  String _matchingQuery = '', _matchingKind = '';
  static const gold = Color(0xffc3a46b);
  static const kinds = {
    'all': 'Tutte le memorie',
    'character': 'Personaggi',
    'campaign': 'Campagna',
    'creature': 'Bestiario personale',
    'place': 'Luoghi conosciuti',
    'npc': 'PNG incontrati',
    'item': 'Oggetti scoperti',
    'quest': 'Missioni',
    'event': 'Eventi',
    'diary': 'Diari',
    'unknown': 'Nomi da classificare',
    'party': 'Party / Alleati',
    'enemy': 'Nemici',
    'dead': 'Morti',
    'obliterated': 'Obliterati / Oblio',
    'fallen_eye': 'Occhi dei Caduti',
    'weapon': 'Armi',
    'armor': 'Armature',
    'shield': 'Scudi',
    'art': 'Art',
    'title': 'Titoli',
    'faction': 'Fazioni',
    'upgrade': 'Potenziamenti',
    'skill': 'Skill',
    'forge': 'Forgiature',
    'crafting': 'Crafting',
  };

  Future<void> _changeState(DiaryEntity entity) async {
    if (widget.onStatusChanged == null ||
        entity.kind == 'diary' ||
        entity.kind == 'campaign') {
      return;
    }
    final next = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('Stato di ${entity.name}'),
        children: [
          for (final entry in diaryProgressStates.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.key),
              child: Text(
                '${entry.value}${widget.statusOf?.call(entity) == entry.key ? ' ✓' : ''}',
              ),
            ),
        ],
      ),
    );
    if (!mounted || next == null) return;
    await widget.onStatusChanged!(entity, next);
    if (mounted) {
      setState(() {
        selected = entity.id;
      });
    }
  }

  Future<void> _nodeMenu(DiaryEntity entity, Offset position) async {
    if (entity.kind == 'diary' || entity.kind == 'campaign') return;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 1, 1),
        Offset.zero & MediaQuery.sizeOf(context),
      ),
      items: [
        if (widget.onStatusChanged != null)
          const PopupMenuItem(value: 'state', child: Text('Cambia stato')),
        if (widget.onRoleChangedWithNote != null ||
            widget.onRoleChanged != null)
          const PopupMenuItem(value: 'role', child: Text('Cambia categoria')),
        const PopupMenuItem(value: 'history', child: Text('Cronologia')),
      ],
    );
    if (!mounted || action == null) return;
    setState(() {
      selected = entity.id;
    });
    if (action == 'state') {
      await _changeState(entity);
      return;
    }
    if (action == 'role') {
      final role = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Categoria di ${entity.name}'),
          children: [
            for (final entry in diaryEditableRoles.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, entry.key),
                child: Text(entry.value),
              ),
          ],
        ),
      );
      if (!mounted || role == null) return;
      if (widget.onRoleChangedWithNote != null) {
        await widget.onRoleChangedWithNote!(entity, role, '');
      } else {
        await widget.onRoleChanged!(entity, role);
      }
      if (mounted) {
        setState(() {
          _matchingEntities = null;
          kind = 'all';
        });
      }
      return;
    }
    if (action == 'history') {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Cronologia di ${entity.name}'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry
                      in widget.statusHistory?.call(entity) ??
                          const <Map<String, dynamic>>[])
                    ListTile(
                      title: Text(
                        '${diaryProgressStates[entry['from']] ?? entry['from']} → ${diaryProgressStates[entry['to']] ?? entry['to']}',
                      ),
                      subtitle: Text('${entry['at']}'),
                    ),
                  for (final entry
                      in widget.roleHistory?.call(entity) ??
                          const <Map<String, dynamic>>[])
                    ListTile(
                      title: Text(
                        '${diaryEditableRoles[entry['from']] ?? entry['from']} → ${diaryEditableRoles[entry['to']] ?? entry['to']}',
                      ),
                      subtitle: Text('${entry['at']}'),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    widget.knowledgeChanges?.addListener(_knowledgeChanged);
    selected = 'character:${diaryKey(widget.author)}';
    if (widget.memory.entities.containsKey(
      'campaign:${diaryKey(widget.author)}',
    )) {
      selected = 'campaign:${diaryKey(widget.author)}';
    }
    if (!widget.memory.entities.containsKey(selected)) selected = null;
  }

  void _knowledgeChanged() {
    _matchingEntities = null;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.knowledgeChanges?.removeListener(_knowledgeChanged);
    super.dispose();
  }

  String tr(String it, String en) => widget.english ? en : it;

  String _eyeRole(DiaryEntity entity) {
    if (entity.id.startsWith('combat-dead:')) {
      final events = widget.memory
          .backlinks(entity.id)
          .where(
            (r) => r.to == entity.id && r.evidence.document.isFightReceipt,
          );
      if (events.any((r) => r.state == 'killed')) return 'dead';
      if (events.any((r) => r.state == 'escaped' || r.state == 'we_escaped')) {
        return 'fled';
      }
    }
    return widget.eyeRole?.call(entity) ?? entity.kind;
  }

  void _openBranches({String? focus}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (route) => OculumStoryBranches(
          memory: widget.memory,
          english: widget.english,
          power: widget.ownerTotalPower,
          initialFocus: focus,
          eyeRole: _eyeRole,
          onOpen: showSource,
          onSelect: (id) {
            Navigator.of(route).pop();
            setState(() {
              selected = id;
              timelineLimit = 60;
              page = 0;
            });
          },
        ),
      ),
    );
  }

  void showSource(DiaryEvidence evidence) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${evidence.document.author} · ${evidence.document.diary}\n${evidence.document.title}',
        ),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    if (evidence.document.day > 0)
                      tr(
                        'Giorno ${evidence.document.day}',
                        'Day ${evidence.document.day}',
                      ),
                    if (evidence.document.isRecorded)
                      tr('Esito registrato', 'Recorded outcome')
                    else
                      tr('Frase originale', 'Original text'),
                  ].join(' · '),
                  style: const TextStyle(color: gold),
                ),
                const SizedBox(height: 12),
                SelectableText.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: evidence.document.text.substring(
                          0,
                          evidence.start,
                        ),
                      ),
                      TextSpan(
                        text: evidence.quote,
                        style: const TextStyle(
                          color: gold,
                          backgroundColor: Color(0xff302537),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextSpan(
                        text: evidence.document.text.substring(evidence.end),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('Chiudi', 'Close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.canView?.call() == false) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('MAPPA DEGLI OCCHI', 'EYE MAP'))),
        body: Center(
          child: Text(
            tr(
              'Riapri la mappa dalla scheda attiva.',
              'Reopen the map from the active sheet.',
            ),
          ),
        ),
      );
    }
    final memory = widget.memory;
    final powerSize = min(
      22.0,
      8 * log(1 + max(0, widget.ownerTotalPower) / 40),
    );
    final matches =
        _matchingEntities != null &&
            _matchingQuery == query &&
            _matchingKind == kind
        ? _matchingEntities!
        : (memory.entities.values
              .where(
                (e) =>
                    (kind == 'all' || kind == e.kind) &&
                    (e.name.toLowerCase().contains(query.toLowerCase()) ||
                        e.aliases.any(
                          (alias) =>
                              alias.toLowerCase().contains(query.toLowerCase()),
                        )),
              )
              .toList()
            ..sort((a, b) {
              final byWeight = memory
                  .importance(b.id)
                  .compareTo(memory.importance(a.id));
              return byWeight == 0 ? a.name.compareTo(b.name) : byWeight;
            }));
    _matchingEntities = matches;
    _matchingQuery = query;
    _matchingKind = kind;
    final related = selected == null
        ? <DiaryRelation>[]
        : memory.backlinks(selected!);
    final neighbors = related
        .map((r) => r.from == selected ? r.to : r.from)
        .toSet()
        .where((id) => id != selected)
        .toList();
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final pageSize = narrow
        ? 4
        : MediaQuery.sizeOf(context).width < 1000
        ? 6
        : 10;
    final maxPage = max(0, (neighbors.length - 1) ~/ pageSize);
    final currentPage = min(page, maxPage);
    final shown = neighbors
        .skip(currentPage * pageSize)
        .take(pageSize)
        .toList();
    final center = memory.entities[selected];
    final ordered = related.indexed.toList()
      ..sort((a, b) {
        final day = a.$2.evidence.document.compareDay(b.$2.evidence.document);
        return day == 0 ? a.$1.compareTo(b.$1) : day;
      });
    final chronology = ordered.map((entry) => entry.$2).toList();
    return Scaffold(
      backgroundColor: const Color(0xff090910),
      appBar: AppBar(
        title: Text(tr('MAPPA DEGLI OCCHI', 'EYE MAP')),
        backgroundColor: const Color(0xff17121e),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr(
              'Le parole restano. Gli Occhi ricordano.',
              'Words endure. The Eyes remember.',
            ),
            style: const TextStyle(color: gold, fontSize: 22),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              if (widget.onHighlights != null)
                FilledButton.icon(
                  onPressed: widget.onHighlights,
                  icon: const Icon(Icons.bookmarks_outlined),
                  label: Text(tr('Occhi dei Ricordi', 'Eyes of Memory')),
                ),
              FilledButton.tonalIcon(
                key: const ValueKey('eye-story-all'),
                onPressed: () => _openBranches(),
                icon: const Icon(Icons.account_tree_outlined),
                label: Text(tr('Diramazioni della trama', 'Story branches')),
              ),
              if (center != null)
                TextButton.icon(
                  onPressed: () => _openBranches(focus: center.id),
                  icon: const Icon(Icons.route_outlined),
                  label: Text(tr('Segui questo ramo', 'Follow this branch')),
                ),
            ],
          ),
          Text(
            tr(
              'Gli occhi rossi ricordano una fuga. Il colpo finale confermato lascia un occhio morto. Apri un legame per leggere la fonte.',
              'Red eyes mark an escape. A confirmed final blow leaves a dead eye. Open a link to read its source.',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              labelText: tr('Cerca una memoria', 'Search memories'),
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (value) => setState(() {
              query = value;
            }),
          ),
          const SizedBox(height: 8),
          if (narrow)
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: kind,
              decoration: const InputDecoration(
                labelText: 'Archivio delle memorie',
              ),
              items: kinds.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
              onChanged: (value) => setState(() {
                kind = value ?? 'all';
              }),
            )
          else
            Wrap(
              spacing: 6,
              children: kinds.entries
                  .map(
                    (e) => ChoiceChip(
                      label: Text(e.value),
                      selected: kind == e.key,
                      onSelected: (_) => setState(() {
                        kind = e.key;
                      }),
                    ),
                  )
                  .toList(),
            ),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nessuna memoria. Scrivi nel Diario o collega un nome con [[luogo:Bosco Nero]], [[png:Arven]], [[oggetto:Sigillo]] o [[missione:La torre]].',
              ),
            ),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: matches.length,
              separatorBuilder: (_, index) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final e = matches[index];
                return Center(
                  child: GestureDetector(
                    onSecondaryTapDown: (details) =>
                        _nodeMenu(e, details.globalPosition),
                    onLongPress: () => _changeState(e),
                    child: ActionChip(
                      avatar: OculumMemoryEye(role: _eyeRole(e), size: 24),
                      label: Text(e.name),
                      onPressed: () => setState(() {
                        selected = e.id;
                        page = 0;
                        timelineLimit = 60;
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
          if (center != null) ...[
            if (widget.statusOf != null &&
                center.kind != 'diary' &&
                center.kind != 'campaign')
              ListTile(
                title: Text(
                  'Stato: ${diaryProgressStates[widget.statusOf!(center)] ?? widget.statusOf!(center)}',
                ),
                trailing: widget.onStatusChanged == null
                    ? null
                    : IconButton(
                        tooltip: 'Cambia stato',
                        icon: const Icon(Icons.edit_note),
                        onPressed: () => _changeState(center),
                      ),
              ),
            if ((widget.statusHistory?.call(center) ?? const []).isNotEmpty)
              ExpansionTile(
                title: const Text('Cronologia degli stati'),
                children: [
                  for (final entry in widget.statusHistory!(center))
                    ListTile(
                      title: Text(
                        '${diaryProgressStates[entry['from']] ?? entry['from']} → ${diaryProgressStates[entry['to']] ?? entry['to']}',
                      ),
                      subtitle: Text('${entry['at']}'),
                    ),
                ],
              ),
            Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${center.name} · ${diaryEditableRoles[center.kind] ?? kinds[center.kind] ?? center.kind}',
                  style: const TextStyle(color: gold),
                ),
                if (center.id.startsWith('combat-dead:'))
                  if (widget.personalEye?.call(center) case final personal?)
                    Chip(
                      key: const ValueKey('memory-personal-eye'),
                      avatar: OculumMemoryEye(role: personal),
                      label: Text(tr('Occhio personale', 'Personal eye')),
                    ),
                if (widget.onEyeChanged != null &&
                    center.kind != 'campaign' &&
                    center.kind != 'diary')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Scegli occhio'),
                    onPressed: () async {
                      final choice = await showDialog<String>(
                        context: context,
                        builder: (context) => SimpleDialog(
                          title: Text('Occhio di ${center.name}'),
                          children: [
                            for (final eye in diaryEyeChoices.entries)
                              SimpleDialogOption(
                                onPressed: () =>
                                    Navigator.pop(context, eye.key),
                                child: Row(
                                  children: [
                                    OculumMemoryEye(role: eye.key, size: 40),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(eye.value)),
                                  ],
                                ),
                              ),
                            SimpleDialogOption(
                              onPressed: () =>
                                  Navigator.pop(context, 'automatic'),
                              child: const Text('Automatico dal ruolo'),
                            ),
                          ],
                        ),
                      );
                      if (choice == null || !mounted) return;
                      await widget.onEyeChanged!(
                        center,
                        choice == 'automatic' ? null : choice,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                if ((widget.onRoleChanged != null ||
                        widget.onRoleChangedWithNote != null) &&
                    center.kind != 'campaign' &&
                    center.kind != 'diary')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Cambia ruolo'),
                    onPressed: () async {
                      final role = await showDialog<String>(
                        context: context,
                        builder: (context) => SimpleDialog(
                          title: Text('Ruolo di ${center.name}'),
                          children: [
                            for (final entry in diaryEditableRoles.entries)
                              SimpleDialogOption(
                                onPressed: () =>
                                    Navigator.pop(context, entry.key),
                                child: Text(
                                  '${entry.value}${entry.key == center.kind ? ' ✓' : ''}',
                                ),
                              ),
                          ],
                        ),
                      );
                      if (role == null || role == center.kind) return;
                      if (!mounted || !context.mounted) return;
                      if (widget.onRoleChangedWithNote != null) {
                        var draft = '';
                        final note = await showDialog<String>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Nota del cambiamento'),
                            content: SizedBox(
                              width: 480,
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${center.name}: ${diaryEditableRoles[center.kind] ?? center.kind} → ${diaryEditableRoles[role] ?? role}',
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      minLines: 3,
                                      maxLines: 6,
                                      decoration: const InputDecoration(
                                        labelText: 'Nota facoltativa',
                                        hintText:
                                            'Ucciso da [[Hoshy]] nel [[Bosco Nero]].',
                                        border: OutlineInputBorder(),
                                      ),
                                      onChanged: (value) => draft = value,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Nomi conosciuti e collegamenti [[Nome]] creano legami con questa nota come fonte. Per indicare chi lo ha ucciso, scrivi «Ucciso da Nome». La nota resta nella cronologia dell’Occhio; il Diario originale resta intatto.',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text('Annulla'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(context, draft),
                                child: const Text('Conferma cambiamento'),
                              ),
                            ],
                          ),
                        );
                        if (note == null || !mounted) return;
                        await widget.onRoleChangedWithNote!(center, role, note);
                      } else {
                        await widget.onRoleChanged!(center, role);
                      }
                      if (!mounted) return;
                      setState(() {
                        _matchingEntities = null;
                        kind = 'all';
                      });
                    },
                  ),
                if (widget.onNameChanged != null &&
                    center.kind != 'campaign' &&
                    center.kind != 'diary')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Rinomina'),
                    onPressed: () async {
                      var draft = center.name;
                      final form = GlobalKey<FormState>();
                      final name = await showDialog<String>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Correggi il nome nella tua mappa'),
                          content: Form(
                            key: form,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'La frase originale del Diario resta la fonte. Il nome precedente rimane un alias.',
                                ),
                                TextFormField(
                                  initialValue: center.name,
                                  onChanged: (value) => draft = value,
                                  maxLength: 120,
                                  autofocus: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Nome corretto',
                                  ),
                                  validator: (value) =>
                                      value == null ||
                                          value.trim().isEmpty ||
                                          value.contains(RegExp(r'[\n\r\[\]|]'))
                                      ? 'Inserisci un nome valido'
                                      : null,
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Annulla'),
                            ),
                            FilledButton(
                              onPressed: () {
                                if (form.currentState!.validate()) {
                                  Navigator.pop(context, draft.trim());
                                }
                              },
                              child: const Text('Salva solo per me'),
                            ),
                          ],
                        ),
                      );
                      if (!mounted || name == null) return;
                      await widget.onNameChanged!(center, name);
                      _matchingEntities = null;
                      if (mounted) setState(() {});
                    },
                  ),
                if (widget.onShareKnowledge != null &&
                    center.kind != 'campaign' &&
                    center.kind != 'diary')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Condividi con il party'),
                    onPressed: () => widget.onShareKnowledge!(center),
                  ),
              ],
            ),
            if ((widget.roleHistory?.call(center) ?? const []).isNotEmpty)
              ExpansionTile(
                title: const Text('Evoluzione del ruolo'),
                children: [
                  for (final change in widget.roleHistory!(center))
                    ListTile(
                      dense: true,
                      title: Text(
                        '${diaryEditableRoles[change['from']] ?? change['from']} → ${diaryEditableRoles[change['to']] ?? change['to']}',
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${change['at'] ?? ''}'),
                          if ('${change['note'] ?? ''}'.isNotEmpty)
                            SelectableText('${change['note']}'),
                        ],
                      ),
                    ),
                ],
              ),
            if ((widget.nameHistory?.call(center) ?? const []).isNotEmpty)
              ExpansionTile(
                title: const Text('Evoluzione del nome'),
                children: [
                  for (final change in widget.nameHistory!(center))
                    ListTile(
                      dense: true,
                      title: Text('${change['from']} → ${change['to']}'),
                      subtitle: Text('${change['at'] ?? ''}'),
                    ),
                ],
              ),
            SizedBox(
              height: 620,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final origin = Offset(width / 2, 285);
                  final columns = (shown.length + 1) ~/ 2;
                  double nodeWidth(String id) => min(
                    id == center.id ? width : width / max(1, columns) - 6,
                    116 + powerSize + min(60.0, memory.importance(id) * 4),
                  );
                  final positions = <String, Offset>{center.id: origin};
                  for (int i = 0; i < shown.length; i++) {
                    final upper = i < columns;
                    final count = upper ? columns : shown.length - columns;
                    final col = upper ? i : i - columns;
                    positions[shown[i]] = Offset(
                      width * (col + .5) / count,
                      upper ? 70 : 505,
                    );
                  }
                  return InteractiveViewer(
                    minScale: .5,
                    maxScale: 2.5,
                    constrained: false,
                    child: SizedBox(
                      width: width,
                      height: 620,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _ConstellationPainter(
                                positions,
                                center.id,
                                {
                                  for (final id in shown)
                                    id: related
                                        .where(
                                          (r) => r.from == id || r.to == id,
                                        )
                                        .map(
                                          (r) => diaryStateLabel(
                                            r.state,
                                            english: widget.english,
                                          ),
                                        )
                                        .toSet()
                                        .take(2)
                                        .join(' · '),
                                },
                                Theme.of(
                                  context,
                                ).textTheme.bodySmall?.fontFamily,
                              ),
                            ),
                          ),
                          for (final entry in positions.entries)
                            Positioned(
                              left: entry.value.dx - nodeWidth(entry.key) / 2,
                              top:
                                  entry.value.dy -
                                  (entry.key == selected ? 42 : 32) -
                                  min(15.0, memory.importance(entry.key)) -
                                  powerSize / 2,
                              width: nodeWidth(entry.key),
                              child: Semantics(
                                button: true,
                                label: memory.entities[entry.key]!.name,
                                child: InkWell(
                                  onSecondaryTapDown: (details) => _nodeMenu(
                                    memory.entities[entry.key]!,
                                    details.globalPosition,
                                  ),
                                  onLongPress: () =>
                                      _changeState(memory.entities[entry.key]!),
                                  onTap: () => setState(() {
                                    selected = entry.key;
                                    page = 0;
                                    timelineLimit = 60;
                                  }),
                                  child: Column(
                                    children: [
                                      OculumMemoryEye(
                                        role: _eyeRole(
                                          memory.entities[entry.key]!,
                                        ),
                                        size:
                                            (entry.key == selected
                                                ? 84.0
                                                : 64.0) +
                                            powerSize +
                                            min(
                                              30.0,
                                              memory.importance(entry.key) * 2,
                                            ),
                                      ),
                                      Text(
                                        '${memory.entities[entry.key]!.name} · ${memory.mentionCount(entry.key)}',
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: gold,
                                          backgroundColor: Color(0xff090910),
                                          fontWeight: FontWeight.bold,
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
                },
              ),
            ),
            if (neighbors.length > pageSize)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: currentPage > 0
                        ? () => setState(() {
                            page = currentPage - 1;
                          })
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    'Legami ${currentPage + 1}/${maxPage + 1} · ${neighbors.length} nodi',
                  ),
                  IconButton(
                    onPressed: currentPage < maxPage
                        ? () => setState(() {
                            page = currentPage + 1;
                          })
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            Text(
              '${center.name} · ${tr('Cronologia e collegamenti', 'Timeline and links')}',
              style: const TextStyle(color: gold, fontSize: 20),
            ),
            if (memory.diariesFor(center.id).length > 1)
              Text('Risonanze: ${memory.diariesFor(center.id).join(' · ')}'),
            for (final r in chronology.take(timelineLimit))
              Card(
                color: const Color(0xff17121e),
                child: ListTile(
                  key: ValueKey(
                    'memory_${r.evidence.document.id}_${r.evidence.start}_${r.from}_${r.to}_${r.state}',
                  ),
                  leading: const Icon(Icons.link, color: gold),
                  title: Text(
                    '${memory.entities[r.from]!.name} · ${diaryStateLabel(r.state, english: widget.english)} · ${memory.entities[r.to]!.name}',
                  ),
                  subtitle: Text(
                    [
                      if (r.evidence.document.day > 0)
                        '${tr('Giorno', 'Day')} ${r.evidence.document.day}',
                      '${r.evidence.document.diary}\n${r.evidence.quote}',
                    ].join(' · '),
                  ),
                  onTap: () => showSource(r.evidence),
                ),
              ),
            if (chronology.length > timelineLimit)
              OutlinedButton(
                onPressed: () => setState(() {
                  timelineLimit += 60;
                }),
                child: Text(
                  'Altri legami · $timelineLimit/${chronology.length} mostrati',
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ConstellationPainter extends CustomPainter {
  _ConstellationPainter(
    this.positions,
    this.center,
    this.labels,
    this.fontFamily,
  );
  final Map<String, Offset> positions;
  final String center;
  final Map<String, String> labels;
  final String? fontFamily;
  @override
  void paint(Canvas canvas, Size size) {
    final origin = positions[center]!;
    final paint = Paint()
      ..color = const Color(0xff796448)
      ..strokeWidth = 1;
    // At the midpoint the rays converge, even when the nodes fit. Keep each
    // caption in its own node's column and join the two segments there.
    final upper = positions.values.where((p) => p.dy < origin.dy).length;
    final lower = positions.values.where((p) => p.dy > origin.dy).length;
    for (final entry in labels.entries) {
      final point = positions[entry.key];
      if (point == null) continue;
      final above = point.dy < origin.dy;
      final count = above ? upper : lower;
      final middle = Offset(point.dx, above ? origin.dy - 95 : origin.dy + 138);
      canvas.drawLine(origin, middle, paint);
      canvas.drawLine(middle, point, paint);
      final text =
          TextPainter(
            text: TextSpan(
              text: entry.value,
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 10,
                color: Color(0xffc3a46b),
                backgroundColor: Color(0xdd090910),
              ),
            ),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            maxLines: 2,
            ellipsis: '…',
          )..layout(
            maxWidth: (size.width / max(1, count) - 8)
                .clamp(1.0, 110.0)
                .toDouble(),
          );
      text.paint(canvas, middle - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
    final ring = Paint()
      ..color = const Color(0x335f397a)
      ..style = PaintingStyle.stroke;
    for (final radius in [65.0, 120.0, 200.0]) {
      canvas.drawCircle(origin, radius, ring);
    }
    final stars = Random(19);
    for (int i = 0; i < 90; i++) {
      canvas.drawCircle(
        Offset(
          stars.nextDouble() * size.width,
          stars.nextDouble() * size.height,
        ),
        i % 3 == 0 ? 1.4 : .7,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationPainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.fontFamily != fontFamily ||
      !mapEquals(oldDelegate.positions, positions) ||
      !mapEquals(oldDelegate.labels, labels);
}
