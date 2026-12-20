import 'package:flutter/material.dart';
import '../services/oculum_diary_memory.dart';
import '../services/oculum_memory_notes.dart';

typedef EyeBook = ({
  Map<String, String> owners,
  Set<String> writable,
  List<EyeNote> notes,
  List<DiaryDocument> receipts,
});

class OculumMemoryNotesPage extends StatefulWidget {
  const OculumMemoryNotesPage({
    super.key,
    required this.campaign,
    required this.readBook,
    required this.save,
    required this.changes,
    this.english = false,
  });

  final String campaign;
  final EyeBook? Function() readBook;
  final Future<bool> Function(EyeNote, String) save;
  final Listenable changes;
  final bool english;

  @override
  State<OculumMemoryNotesPage> createState() => _MemoryNotesState();
}

class _MemoryNotesState extends State<OculumMemoryNotesPage> {
  String _query = '';
  String _tr(String it, String en) => widget.english ? en : it;

  Future<void> _edit(
    EyeBook book, {
    EyeNote? note,
    DiaryDocument? source,
  }) async {
    var tag = note?.tag ?? source?.ownerTag ?? book.writable.first;
    var text = note?.text ?? '';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ListenableBuilder(
        listenable: widget.changes,
        builder: (context, _) {
          final current = widget.readBook();
          if (current == null || !current.writable.contains(tag)) {
            return AlertDialog(
              content: Text(
                _tr(
                  'La scheda non è più modificabile.',
                  'The sheet is no longer editable.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(_tr('Chiudi', 'Close')),
                ),
              ],
            );
          }
          return StatefulBuilder(
            builder: (context, update) => AlertDialog(
              scrollable: true,
              title: Text(_tr('Ricordo breve', 'Brief memory')),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (note == null &&
                        source == null &&
                        current.writable.length > 1)
                      DropdownButtonFormField<String>(
                        initialValue: tag,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: _tr('Scheda', 'Sheet'),
                        ),
                        items: [
                          for (final id in current.writable)
                            DropdownMenuItem(
                              value: id,
                              child: Text(
                                current.owners[id]!,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (id) {
                          if (id == null ||
                              !context.mounted ||
                              widget.readBook()?.writable.contains(id) !=
                                  true) {
                            return;
                          }
                          update(() => tag = id);
                        },
                      )
                    else
                      Text(current.owners[tag]!),
                    if (source != null) ...[
                      const SizedBox(height: 8),
                      Text(source.text),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      autofocus: true,
                      initialValue: text,
                      minLines: 2,
                      maxLines: 5,
                      maxLength: eyeNoteLength,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: _tr('Cosa vuoi ricordare?', 'What matters?'),
                      ),
                      onChanged: (value) => update(() => text = value),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(_tr('Annulla', 'Cancel')),
                ),
                FilledButton(
                  onPressed: validEyeText(text) && text.trim() != note?.text
                      ? () => Navigator.pop(context, true)
                      : null,
                  child: Text(_tr('Salva', 'Save')),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || result != true) return;
    final original =
        note ??
        (
          campaign: widget.campaign,
          tag: tag,
          id: source?.id ?? 'note:${DateTime.now().microsecondsSinceEpoch}',
          text: '',
          revision: 0,
        );
    final saved = await widget.save(original, text);
    if (!mounted) return;
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              'Modifica non applicata. Controlla la scheda, il ricordo e i permessi.',
              'Edit not applied. Check the sheet, memory and permissions.',
            ),
          ),
        ),
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.changes,
    builder: (context, _) {
      final book = widget.readBook();
      final title = _tr('Occhi dei Ricordi', 'Eyes of Memory');
      if (book == null || book.owners.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: Text(title)),
          body: Center(
            child: Text(
              _tr('Nessuna scheda accessibile.', 'No accessible sheet.'),
            ),
          ),
        );
      }
      final annotations = {
        for (final note in book.notes) (note.tag, note.id): note,
      };
      final rows =
          <({String tag, EyeNote? note, DiaryDocument? source})>[
            for (final note in book.notes.reversed)
              if (note.id.startsWith('note:'))
                (tag: note.tag, note: note, source: null),
            for (final source in book.receipts)
              (
                tag: source.ownerTag,
                note: annotations[(source.ownerTag, source.id)],
                source: source,
              ),
          ]..removeWhere(
            (row) => ![
              book.owners[row.tag],
              row.note?.text,
              row.source?.title,
              row.source?.text,
            ].any((s) => s?.toLowerCase().contains(_query) == true),
          );
      return Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            if (book.writable.isNotEmpty)
              IconButton(
                tooltip: _tr('Aggiungi ricordo', 'Add memory'),
                icon: const Icon(Icons.add),
                onPressed: () => _edit(book),
              ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: rows.isEmpty ? 3 : rows.length + 2,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return TextField(
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                      decoration: InputDecoration(
                        labelText: _tr(
                          'Cerca per nome o parola',
                          'Search by name or word',
                        ),
                        prefixIcon: const Icon(Icons.search),
                        border: const OutlineInputBorder(),
                      ),
                    );
                  }
                  if (index == 1) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _tr(
                          'Le note restano locali alla campagna. Gli eventi confermati rimangono invariati.',
                          'Notes stay local to the campaign. Confirmed events remain unchanged.',
                        ),
                      ),
                    );
                  }
                  if (rows.isEmpty) {
                    return Text(
                      _tr('Nessun ricordo trovato.', 'No memories found.'),
                    );
                  }
                  final row = rows[index - 2];
                  final source = row.source;
                  final editable = book.writable.contains(row.tag);
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      title: Text(
                        book.owners[row.tag]!,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (row.note != null)
                            Text(
                              row.note!.text,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          if (source != null)
                            Text('${source.title} · ${source.text}'),
                        ],
                      ),
                      trailing: editable
                          ? Tooltip(
                              message: _tr('Modifica nota', 'Edit note'),
                              child: const Icon(Icons.edit_outlined),
                            )
                          : const Icon(Icons.lock_outline),
                      onTap: editable
                          ? () => _edit(book, note: row.note, source: source)
                          : null,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}
