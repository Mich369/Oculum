import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/oculum_diary_memory.dart';
import 'oculum_memory_eye.dart';

/// Branches are a read-only projection of the already authorised memory.
/// A diary sentence can produce several edges but has only one source.
class OculumStoryBranches extends StatefulWidget {
  const OculumStoryBranches({
    super.key,
    required this.memory,
    required this.english,
    required this.power,
    required this.onOpen,
    required this.onSelect,
    this.eyeRole,
    this.initialFocus,
  });
  final DiaryMemory memory;
  final bool english;
  final int power;
  final ValueChanged<DiaryEvidence> onOpen;
  final ValueChanged<String> onSelect;
  final String? initialFocus;
  final String Function(DiaryEntity)? eyeRole;

  @override
  State<OculumStoryBranches> createState() => _StoryBranchesState();
}

class _StoryBranchesState extends State<OculumStoryBranches> {
  String? focus;
  final search = TextEditingController();
  DiarySource? scope;
  String tr(String it, String en) => widget.english ? en : it;
  static const gold = Color(0xffe6c27e);
  static const red = Color(0xffff746e);

  @override
  void initState() {
    super.initState();
    focus = widget.initialFocus;
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final memory = widget.memory;
    final ordered = <(String, int, int), List<DiaryRelation>>{};
    final focusId = focus;
    final selected = memory.entities[focusId];
    final needle = search.text.toLowerCase().trim();
    final available = <DiarySource>{};
    for (final relation in memory.relations) {
      final ev = relation.evidence;
      final doc = ev.document;
      available.add(doc.source);
      if (scope != null && doc.source != scope) continue;
      final key = (doc.id, ev.start, ev.end);
      (ordered[key] ??= []).add(relation);
    }
    final branches = ordered.values
        .where((links) {
          // Keep the entire scene, including siblings, when following one actor.
          if (focusId != null &&
              !links.any((r) => r.from == focusId || r.to == focusId)) {
            return false;
          }
          if (needle.isEmpty) return true;
          final ev = links.first.evidence;
          final doc = ev.document;
          return [
            doc.author,
            doc.title,
            doc.diary,
            ev.quote,
            for (final r in links) ...[
              memory.entities[r.from]?.name ?? '',
              memory.entities[r.to]?.name ?? '',
              diaryStateLabel(r.state, english: widget.english),
            ],
          ].any((s) => s.toLowerCase().contains(needle));
        })
        .indexed
        .toList();
    // Stable ordering on a shared day, including two events in the same Fight.
    branches.sort((a, b) {
      final cmp = a.$2.first.evidence.document.compareDay(
        b.$2.first.evidence.document,
      );
      return cmp != 0 ? cmp : a.$1.compareTo(b.$1);
    });
    final power = math.min(
      10.0,
      4 * math.log(1 + math.max(0, widget.power) / 40),
    );
    return Scaffold(
      backgroundColor: const Color(0xff090910),
      appBar: AppBar(
        backgroundColor: const Color(0xff17121e),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(tr('Diramazioni della trama', 'Story branches')),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView.builder(
              key: ValueKey((scope, focusId)),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
              itemCount: branches.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: search,
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          labelText: tr(
                            'Cerca in tutta la trama',
                            'Search the story',
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final entry in <DiarySource?, String>{
                            null: tr('Tutto', 'All'),
                            DiarySource.diary: tr(
                              'Diari e note',
                              'Journals & notes',
                            ),
                            DiarySource.fight: 'Fight',
                            if (available.contains(DiarySource.rebirth))
                              DiarySource.rebirth: 'Rebirth',
                            if (available.contains(DiarySource.quest))
                              DiarySource.quest: 'Quest',
                            if (available.contains(DiarySource.resurrection))
                              DiarySource.resurrection: tr(
                                'Resurrezione',
                                'Resurrection',
                              ),
                          }.entries)
                            ChoiceChip(
                              label: Text(entry.value),
                              selected: scope == entry.key,
                              onSelected: (_) =>
                                  setState(() => scope = entry.key),
                            ),
                          if (selected != null)
                            InputChip(
                              onPressed: () => setState(() => focus = null),
                              label: Text(
                                selected.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onDeleted: () => setState(() => focus = null),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        tr(
                          "${branches.length} ${branches.length == 1 ? 'passaggio' : 'passaggi'} · Potenza totale ${widget.power}",
                          "${branches.length} ${branches.length == 1 ? 'entry' : 'entries'} · Total power ${widget.power}",
                        ),
                        style: const TextStyle(color: gold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr(
                          'Tocca un nome per seguirne il ramo. Apri una voce per leggere la fonte.',
                          'Tap a name to follow its branch. Open an entry to read its source.',
                        ),
                      ),
                      if (branches.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 28),
                          child: Text(
                            tr(
                              'Nessuna fonte corrispondente.',
                              'No matching sources.',
                            ),
                          ),
                        ),
                    ],
                  );
                }
                final links = branches[index - 1].$2;
                final evidence = links.first.evidence;
                final doc = evidence.document;
                final receipt = doc.isFightReceipt;
                final first = links.first;
                final escaped = receipt && first.state != 'killed';
                final ids = {
                  for (final link in links) ...[link.from, link.to],
                };
                final entities =
                    ids
                        .map((id) => memory.entities[id])
                        .whereType<DiaryEntity>()
                        .where(
                          (e) =>
                              e.kind != 'diary' &&
                              e.kind != 'campaign' &&
                              e.kind != 'event',
                        )
                        .toList()
                      ..sort(
                        (a, b) => memory
                            .importance(b.id)
                            .compareTo(memory.importance(a.id)),
                      );
                final size =
                    25.0 +
                    power +
                    math.min(
                      12.0,
                      entities.isEmpty
                          ? 0.0
                          : memory.importance(
                              receipt ? first.to : entities.first.id,
                            ),
                    );
                final tint = escaped
                    ? red
                    : receipt
                    ? const Color(0xffbab8d0)
                    : gold;
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 50,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: Center(
                                child: Container(
                                  width: 1,
                                  color: const Color(0xff645239),
                                ),
                              ),
                            ),
                            Container(
                              color: const Color(0xff090910),
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: OculumMemoryEye(
                                role: receipt
                                    ? (escaped ? 'fled' : 'dead')
                                    : 'story',
                                size: size,
                                color: tint,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Card(
                          color: const Color(0xff1d1723),
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    if (doc.day > 0)
                                      tr('Giorno ${doc.day}', 'Day ${doc.day}')
                                    else if (doc.isRecorded)
                                      tr('Data sconosciuta', 'Unknown date'),
                                    if (receipt) 'Fight' else doc.diary,
                                    doc.author,
                                  ].where((s) => s.isNotEmpty).join('  ·  '),
                                  style: const TextStyle(
                                    color: Color(0xffd1c6b8),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  doc.title,
                                  style: TextStyle(
                                    color: tint,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  evidence.quote.trim().replaceAllMapped(
                                    RegExp(r'\[\[([^\]\n]+)\]\]'),
                                    (m) => m[1]!
                                        .split('|')
                                        .first
                                        .split(':')
                                        .last
                                        .trim(),
                                  ),
                                  maxLines: 5,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xffeee6d9),
                                    height: 1.35,
                                  ),
                                ),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    for (final entity in entities)
                                      ActionChip(
                                        avatar: OculumMemoryEye(
                                          role: receipt && entity.id == first.to
                                              ? (escaped ? 'fled' : 'dead')
                                              : widget.eyeRole?.call(entity) ??
                                                    entity.kind,
                                          size: 20,
                                        ),
                                        label: Text(
                                          entity.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        onPressed: () =>
                                            setState(() => focus = entity.id),
                                      ),
                                  ],
                                ),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton(
                                      onPressed: () => widget.onOpen(evidence),
                                      child: Text(
                                        doc.isRecorded
                                            ? tr(
                                                'Esito registrato',
                                                'Recorded outcome',
                                              )
                                            : tr(
                                                'Fonte scritta',
                                                'Written source',
                                              ),
                                      ),
                                    ),
                                    if (entities.isNotEmpty)
                                      TextButton(
                                        onPressed: () => widget.onSelect(
                                          receipt
                                              ? first.to
                                              : entities
                                                    .firstWhere(
                                                      (e) => e.id != focusId,
                                                      orElse: () =>
                                                          entities.first,
                                                    )
                                                    .id,
                                        ),
                                        child: Text(
                                          tr('Apri nella mappa', 'Show on map'),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
