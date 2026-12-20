import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'editor.dart';
import 'local_editor_memory.dart';
import 'local_engine.dart';

export 'local_editor_memory.dart' show localReviewStorageKey;

typedef LocalReviewSource = ({
  Object owner,
  String group,
  String label,
  String name,
  String description,
  String kind,
  int? minimum,
  int? maximum,
  int? cooldown,
});

/// Inline so that a revoked permission tears down the whole view. No popup
/// routes, copied game models, editing controllers or access to sheet storage.
class LocalEditorPanel extends StatefulWidget {
  const LocalEditorPanel({
    super.key,
    required this.english,
    required this.storageKey,
    required this.authorized,
    required this.sources,
  });
  final bool english;
  final String storageKey;
  final bool Function() authorized;
  final List<LocalReviewSource> Function() sources;
  @override
  State<LocalEditorPanel> createState() => _PanelState();
}

class _PanelState extends State<LocalEditorPanel> {
  final engine = LocalReviewEngine();
  late final editor = LocalEditor(engine);
  LocalEditorMemory memory = LocalEditorMemory();
  LocalReviewSource? selected;
  LocalEditReview? result;
  bool open = false,
      help = false,
      models = false,
      remember = false,
      ready = false,
      useModel = false;
  bool confirm = false, remove = false, english = false;
  int page = 0, epoch = 0, progress = 0;
  String? busy, message;
  String field = 'description';

  String t(String it, String en) => widget.english ? en : it;
  bool get current => mounted && widget.authorized();
  bool get idle => busy == null;
  String get original =>
      field == 'description' ? selected!.description : selected!.name;
  bool valid(LocalReviewSource source) =>
      current && widget.sources().contains(source);

  void stop() {
    ++epoch;
    editor.cancel();
    engine.cancel();
    engine.networkAllowed = false;
    busy = null;
  }

  void close() {
    stop();
    selected = null;
    result = null;
    message = null;
    memory = LocalEditorMemory();
    page = 0;
    open = help = models = remember = useModel = confirm = remove = ready =
        false;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LocalEditorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageKey != widget.storageKey || !current) {
      close();
    } else if (selected != null && !valid(selected!)) {
      clearSelection();
    }
  }

  void clearSelection() {
    if (busy == 'review') stop();
    selected = null;
    result = null;
    page = 0;
    message = t(
      'Campo cambiato. Selezionalo di nuovo.',
      'The field changed. Select it again.',
    );
  }

  String error(Object e) {
    if (e is! LocalReviewException) {
      return t(
        'Operazione non riuscita sul dispositivo. Riprova.',
        'Local operation failed. Try again.',
      );
    }
    if (!widget.english) return e.message;
    return switch (e.code) {
      'cancelled' => 'Cancelled.',
      'busy' => 'Another operation is running.',
      'input' => 'Check the text length and format.',
      'integrity' => 'File verification failed. Reinstall the local model.',
      'network' || 'offline' => 'Download unavailable. Check your connection.',
      'timeout' => 'Time limit reached.',
      'storage' => 'Check storage and app permissions.',
      _ => 'The local model is unavailable.',
    };
  }

  Future<void> run(
    String operation,
    Future<void> Function(bool Function()) work,
  ) async {
    if (!current || !idle) return;
    final id = ++epoch;
    bool alive() => id == epoch && current && open;
    setState(() {
      busy = operation;
      message = null;
    });
    try {
      await work(alive);
    } catch (e) {
      if (alive()) message = error(e);
    } finally {
      if (alive()) setState(() => busy = null);
    }
  }

  Future<void> start() async {
    if (!current) return;
    setState(() {
      open = true;
      english = widget.english;
    });
    await run('load', (alive) async {
      final stored = await LocalEditorMemory.load(widget.storageKey);
      if (!alive() || stored == null) return;
      memory = stored;
      remember = true;
    });
  }

  Future<void> save(
    void Function() update, {
    bool erase = false,
    bool feedback = false,
    bool consent = false,
  }) async {
    if (!idle || !current || !open || (!remember && !consent)) return;
    final next = erase
        ? LocalEditorMemory()
        : LocalEditorMemory.decode(memory.encode())!;
    final old = memory;
    final before = remember;
    memory = next;
    update();
    if (!erase) memory.revision++;
    remember = !erase;
    if (!feedback) result = null;
    await run('save', (alive) async {
      try {
        await LocalEditorMemory.save(
          widget.storageKey,
          erase ? null : memory,
          alive,
        );
        if (alive() && erase) {
          message = t(
            'Memoria disattivata e azzerata.',
            'Memory disabled and cleared.',
          );
        }
      } catch (_) {
        if (alive()) {
          memory = old;
          remember = before;
          message = t(
            'Preferenze non salvate. Riprova prima di chiudere.',
            'Preferences not saved. Retry before closing.',
          );
        }
      }
    });
  }

  void choose(LocalReviewSource source) {
    if (!valid(source)) return;
    setState(() {
      selected = source;
      field = source.description.isEmpty ? 'name' : 'description';
      result = null;
      message = null;
    });
  }

  bool duplicate(LocalReviewSource source, String value) {
    if (field != 'name') return false;
    String key(String s) =>
        s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    return widget.sources().any(
      (other) =>
          other.group == source.group &&
          !identical(other.owner, source.owner) &&
          key(other.name) == key(value),
    );
  }

  Future<void> review(LocalReviewSource source) async {
    if (!valid(source) || source != selected) {
      if (current) setState(clearSelection);
      return;
    }
    result = null;
    await run('review', (alive) async {
      final r = await editor.review(
        text: original,
        kind: source.kind,
        field: field,
        language: english ? 'EN' : 'IT',
        facts: {
          if (source.minimum != null) 'cost_min': source.minimum!,
          if (source.maximum != null) 'cost_max': source.maximum!,
          if (source.cooldown != null) 'cooldown_turns': source.cooldown!,
        },
        preferences: memory.preferences,
        acceptedStyle: memory.accepted,
        rejectedStyle: memory.rejected,
        useModel: useModel && field == 'description',
      );
      if (!alive()) return;
      if (!valid(source) || source != selected || r.original != original) {
        setState(clearSelection);
        return;
      }
      if (duplicate(source, r.recommended)) {
        message = t(
          'Questo nome esiste già. Scegline uno distinto.',
          'Name already in use. Choose a distinct name.',
        );
        return;
      }
      result = r;
    });
  }

  Future<void> copy(
    LocalReviewSource source,
    LocalEditReview r,
    String value,
  ) async {
    if (!current || result != r || selected != source || !open) return;
    if (!valid(source) ||
        r.original != original ||
        duplicate(source, value) ||
        (value != r.recommended && value != r.alternative)) {
      setState(clearSelection);
      return;
    }
    await run('copy', (alive) async {
      await Clipboard.setData(ClipboardData(text: value));
      if (alive()) {
        message = t(
          'Copiato. Incolla tu il testo nell’editor.',
          'Copied. Paste the text in the editor yourself.',
        );
      }
    });
  }

  Future<void> checkModel() async {
    setState(() {
      models = true;
      confirm = remove = false;
    });
    if (!engine.supported) return;
    await run('check', (alive) async {
      final available = await engine.isReady();
      if (alive()) {
        ready = available;
        if (!ready) useModel = false;
      }
    });
  }

  Future<void> install() async {
    if (!confirm || !models || !current || !engine.supported || !idle) return;
    confirm = false;
    progress = 0;
    await run('install', (alive) async {
      engine.networkAllowed = true;
      try {
        await engine.install(
          confirmed: true,
          progress: (received, total) {
            if (!alive()) {
              engine.cancel();
              return;
            }
            final percentage = received * 100 ~/ total;
            if (percentage != progress) setState(() => progress = percentage);
          },
        );
        if (alive()) {
          ready = true;
          message = t(
            'Installazione verificata. Puoi attivare il modello.',
            'Installation verified. You can enable the model.',
          );
        }
      } finally {
        engine.networkAllowed = false;
      }
    });
  }

  Future<void> uninstall() async {
    if (!remove || !models || !current || !idle) return;
    remove = false;
    useModel = false;
    await run('remove', (alive) async {
      await engine.uninstall();
      if (alive()) {
        result = null;
        ready = false;
        message = t(
          'File locali del modello rimossi.',
          'Local model files removed.',
        );
      }
    });
  }

  Widget button(
    String text,
    VoidCallback? action, {
    String? key,
    bool active = false,
    bool always = false,
  }) {
    final issued = epoch;
    final enabled = action != null && (idle || always);
    void press() {
      if (issued == epoch && current && (idle || always)) action?.call();
    }

    final label = Text(text, textAlign: TextAlign.center);
    final id = key == null ? null : ValueKey('review.$key');
    return active
        ? FilledButton(key: id, onPressed: enabled ? press : null, child: label)
        : OutlinedButton(
            key: id,
            onPressed: enabled ? press : null,
            child: label,
          );
  }

  Widget row(List<Widget> children) =>
      Wrap(spacing: 6, runSpacing: 4, children: children);
  Widget title(String value) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 4),
    child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
  );

  List<Widget> fields(List<LocalReviewSource> sources) {
    final source = selected;
    if (sources.isEmpty) {
      return [
        Text(
          t(
            'Nessun testo visibile revisionabile.',
            'No visible text to review.',
          ),
        ),
      ];
    }
    if (source == null) {
      final start = page * 4 < sources.length ? page * 4 : 0;
      return [
        title(t('Scegli una Skill o un’Art', 'Select a Skill or Art')),
        for (final (index, entry) in sources.skip(start).take(4).indexed)
          button(
            entry.name.isEmpty ? entry.label : '${entry.label} · ${entry.name}',
            () => choose(entry),
            key: 'pick.${start + index}',
          ),
        if (sources.length > 4)
          row([
            button(
              t('Indietro', 'Previous'),
              start == 0 ? null : () => setState(() => page--),
            ),
            button(
              t('Avanti', 'Next'),
              start + 4 >= sources.length ? null : () => setState(() => page++),
            ),
          ]),
      ];
    }
    final r = result;
    return [
      title(
        source.name.isEmpty ? source.label : '${source.label} · ${source.name}',
      ),
      button(
        t('Cambia campo', 'Choose another'),
        () => setState(() {
          selected = null;
          result = null;
          message = null;
        }),
        key: 'change',
      ),
      row([
        for (final f in ['name', 'description'])
          if (f == 'name'
              ? source.name.isNotEmpty
              : source.description.isNotEmpty)
            button(
              f == 'name' ? t('Nome', 'Name') : t('Descrizione', 'Description'),
              () => setState(() {
                field = f;
                result = null;
                message = null;
              }),
              key: f,
              active: field == f,
            ),
      ]),
      row([
        for (final en in [false, true])
          button(
            en ? 'EN' : 'IT',
            () => setState(() {
              english = en;
              result = null;
              message = null;
            }),
            active: english == en,
            key: en ? 'en' : 'it',
          ),
      ]),
      title(t('Prima', 'Before')),
      Text(original, key: const ValueKey('review.before')),
      button(
        useModel && field == 'description'
            ? t('Rivedi con Qwen', 'Review with Qwen')
            : t('Rivedi gratis', 'Review for free'),
        () => review(source),
        active: true,
        key: 'run',
      ),
      if (r != null) ...[
        Text(r.summary, style: const TextStyle(fontWeight: FontWeight.bold)),
        if (r.modelStatus != null)
          Text(
            r.modelUsed
                ? t(
                    'Qwen ha esaminato gli indizi dell’effetto.',
                    'Qwen reviewed effect clues.',
                  )
                : r.modelStatus == 'unsafe'
                ? t(
                    'Modello escluso per sicurezza.',
                    'Model skipped for safety.',
                  )
                : t(
                    'Modello non disponibile. Ho usato i controlli locali.',
                    'Model unavailable. Local checks used.',
                  ),
          ),
        if (r.changed)
          ...proposal(source, r, r.recommended, r.recommendedStyle, true),
        if (r.alternative != null && !duplicate(source, r.alternative!))
          ...proposal(source, r, r.alternative!, r.alternativeStyle!, false),
        if (r.notes.isNotEmpty) title(t('Motivi', 'Why')),
        for (final note in r.notes) Text(note),
        if (r.checks.isNotEmpty) title(t('Confronto tecnico', 'Rule checks')),
        for (final check in r.checks) Text(check),
      ],
    ];
  }

  List<Widget> proposal(
    LocalReviewSource source,
    LocalEditReview r,
    String value,
    String style,
    bool primary,
  ) {
    final kind = primary ? 'preferred' : 'alternative';
    return [
      title(
        primary
            ? t('Dopo · Consigliata', 'After · Recommended')
            : t('Alternativa', 'Alternative'),
      ),
      Text(value, key: ValueKey('review.$kind')),
      button(
        t('Copia testo', 'Copy text'),
        () => copy(source, r, value),
        key: '$kind.copy',
      ),
      if (remember)
        row([
          for (final accept in [true, false])
            button(
              accept
                  ? t('Preferisco questo stile', 'Prefer this style')
                  : t('Evita questo stile', 'Avoid this style'),
              () {
                if (!valid(source) || r != result || source != selected) return;
                save(() {
                  if (accept) {
                    memory.accepted = style;
                    if (memory.rejected == style) memory.rejected = null;
                  } else {
                    memory.rejected = style;
                    if (memory.accepted == style) memory.accepted = null;
                  }
                }, feedback: true);
              },
              key: '$kind.$accept',
              active: (accept ? memory.accepted : memory.rejected) == style,
            ),
        ]),
    ];
  }

  List<Widget> preferences() {
    final labels = {
      'spelling': t('Ortografia', 'Spelling'),
      'clarity': t('Chiarezza', 'Clarity'),
      'target': t('Bersagli', 'Targets'),
      'duration': t('Durata', 'Duration'),
      'cost': t('Costo', 'Cost'),
      'cooldown': t('Ricarica', 'Cooldown'),
    };
    return [
      Text(
        t(
          'Salva solo preferenze e stili su questo dispositivo, separati per profilo, campagna, ruolo e scheda. Nessun testo salvato.',
          'Only preferences and styles are saved on this device, separately for this profile, campaign, role and sheet. No text is saved.',
        ),
      ),
      if (!remember)
        button(
          t('Consento e attivo la memoria', 'Allow and enable memory'),
          () => save(() {}, consent: true),
          key: 'consent',
        ),
      if (remember) ...[
        row([
          for (final d in ['short', 'full'])
            button(
              d == 'full' ? t('Completo', 'Full') : t('Breve', 'Short'),
              () => save(() => memory.detail = d),
              active: memory.detail == d,
              key: d,
            ),
        ]),
        row([
          for (final f in ['all', 'style', 'rules'])
            button(
              switch (f) {
                'all' => t('Tutto', 'All'),
                'style' => t('Stile', 'Style'),
                _ => t('Regole', 'Rules'),
              },
              () => save(() => memory.focus = f),
              active: memory.focus == f,
              key: f,
            ),
        ]),
        title(t('Priorità · fino a quattro', 'Priorities · up to four')),
        row([
          for (final entry in labels.entries)
            button(
              entry.value,
              memory.priorities.length >= 4 &&
                      !memory.priorities.contains(entry.key)
                  ? null
                  : () => save(() {
                      if (!memory.priorities.remove(entry.key)) {
                        memory.priorities.add(entry.key);
                      }
                    }),
              active: memory.priorities.contains(entry.key),
              key: 'priority.${entry.key}',
            ),
        ]),
        button(
          t('Disattiva e azzera memoria', 'Disable and clear memory'),
          () => save(() {}, erase: true),
          key: 'erase',
        ),
      ],
    ];
  }

  List<Widget> model() {
    final manifest = engine.manifest;
    if (manifest == null) {
      return [
        Text(
          t(
            'Qwen richiede Windows x64 o Linux x64. La revisione gratuita resta disponibile.',
            'Qwen requires Windows x64 or Linux x64. Free review remains available.',
          ),
        ),
      ];
    }
    return [
      title('Qwen3.5-2B · Q4_K_M'),
      Text(
        t(
          'Opzionale. Windows x64 e Linux x64, CPU. Il modello interpreta solo indizi delle descrizioni. La revisione funziona offline.',
          'Optional. Windows x64 and Linux x64, CPU. The model interprets description clues only. Review runs offline.',
        ),
      ),
      if (ready)
        button(
          useModel
              ? t('Disattiva Qwen', 'Disable Qwen')
              : t('Usa Qwen in questa revisione', 'Use Qwen for this review'),
          () => setState(() {
            useModel = !useModel;
            result = null;
          }),
          active: useModel,
          key: 'enable-model',
        ),
      if (!ready) ...[
        Text(
          t(
            'Il download contatta GitHub e Hugging Face. I file sono disponibili per tutti i profili sul dispositivo. Nessun testo viene inviato.',
            'Download contacts GitHub and Hugging Face. Files are shared by all profiles on this device. No text is sent.',
          ),
        ),
        title('Download · ${manifest.downloadBytes} byte'),
        Text(
          '${t("Installato", "Installed")} · ${manifest.installedBytes} byte',
        ),
        title('Unsloth · Apache 2.0 · ${manifest.modelBytes} byte'),
        ...[
          manifest.modelUrl,
          manifest.modelLicenseUrl,
          'SHA-256 · ${manifest.modelSha256}',
        ].map((s) => SelectableText(s)),
        title('llama.cpp b13548 · MIT · ${manifest.runnerBytes} byte'),
        ...[
          manifest.runnerUrl,
          manifest.runnerLicenseUrl,
          'SHA-256 · ${manifest.runnerSha256}',
        ].map((s) => SelectableText(s)),
        if (!confirm)
          button(
            t('Prepara download', 'Prepare download'),
            () => setState(() {
              confirm = true;
              remove = false;
            }),
            key: 'prepare',
          ),
        if (confirm) ...[
          Text(
            t(
              'Vuoi scaricare e verificare entrambi i file ora?',
              'Download and verify both files now?',
            ),
          ),
          button(
            t('Confermo il download', 'Confirm download'),
            install,
            key: 'confirm',
            active: true,
          ),
          button(
            t('Annulla', 'Cancel'),
            () => setState(() => confirm = false),
            key: 'decline',
          ),
        ],
      ],
      if (!remove)
        button(
          t('Rimuovi file del modello', 'Remove model files'),
          () => setState(() {
            remove = true;
            confirm = false;
          }),
          key: 'uninstall',
        ),
      if (remove) ...[
        Text(
          t(
            'Rimuove il modello e il motore per tutti i profili del dispositivo. Conserva schede e preferenze.',
            'Removes the model and engine for all profiles on this device. Sheets and preferences are kept.',
          ),
        ),
        button(
          t('Confermo rimozione', 'Confirm removal'),
          uninstall,
          key: 'remove',
        ),
        button(t('Annulla', 'Cancel'), () => setState(() => remove = false)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!current) return const SizedBox.shrink();
    final sources = open ? widget.sources() : const <LocalReviewSource>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        button(
          open
              ? t('Chiudi assistente', 'Close assistant')
              : t('Assistente di scrittura', 'Writing assistant'),
          open ? () => setState(close) : start,
          key: 'toggle',
          always: busy != 'save',
        ),
        if (open) ...[
          Text(
            t(
              'Revisione locale gratuita. Controlla e copia solo la versione che desideri. La scheda non cambia.',
              'Free local review. Check and copy the version you want. Your sheet stays unchanged.',
            ),
          ),
          ...fields(sources),
          const Divider(),
          button(
            t('Preferenze e memoria', 'Preferences and memory'),
            () => setState(() => help = !help),
            key: 'memory',
          ),
          if (help) ...preferences(),
          button(
            t('Modello facoltativo', 'Optional model'),
            models
                ? () => setState(() {
                    models = confirm = remove = false;
                  })
                : checkModel,
            key: 'model',
          ),
          if (models) ...model(),
          if (!idle) ...[
            LinearProgressIndicator(
              value: busy == 'install' ? progress / 100 : null,
            ),
            if (busy == 'install') Text('$progress%'),
            if (const {'review', 'install', 'check'}.contains(busy))
              button(
                t('Annulla operazione', 'Cancel operation'),
                () {
                  editor.cancel();
                  engine.cancel();
                },
                key: 'cancel',
                always: true,
              ),
          ],
          if (message != null)
            Semantics(liveRegion: true, child: Text(message!)),
        ],
      ],
    );
  }
}
