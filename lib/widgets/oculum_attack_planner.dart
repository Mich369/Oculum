import 'dart:math';
import 'package:flutter/material.dart';
import '../game/oculum_opposed_attack.dart';

/// Critical controls must also be legible without hover, including in
/// translucent themes and when the optional nine-slice art is unavailable.
ButtonStyle oculumFightActionStyle({bool defend = false}) {
  final accent = defend ? const Color(0xff84e4cf) : const Color(0xfff1cf84);
  return FilledButton.styleFrom(
    backgroundColor: accent,
    foregroundColor: const Color(0xff061921),
    iconColor: const Color(0xff061921),
    disabledBackgroundColor: const Color(0xff25363e),
    disabledForegroundColor: const Color(0xffa4b8bc),
    disabledIconColor: const Color(0xffa4b8bc),
    overlayColor: const Color(0xff071921),
    minimumSize: const Size(44, 44),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    backgroundBuilder: (_, _, child) => child ?? const SizedBox.shrink(),
  );
}

enum OculumMapRange {
  close(4, 'Ravvicinata'),
  medium(16, 'Media'),
  long(40, 'Lunga'),
  veryLong(60, 'Molto lunga');

  const OculumMapRange(this.metres, this.label);
  final int metres;
  final String label;
  bool reaches(double distance) => distance <= metres + 1e-9;

  static OculumMapRange forDistance(double metres) =>
      values.where((band) => band.reaches(metres)).firstOrNull ?? veryLong;
}

class OculumAttackChoice {
  const OculumAttackChoice(
    this.id,
    this.name,
    this.bonus, {
    this.color,
    this.featured = false,
  });
  final String id, name;
  final int bonus;
  final Color? color;
  final bool featured;
}

class OculumCombatElement {
  const OculumCombatElement(this.id, this.name, this.color);
  final String id, name;
  final Color color;
}

class OculumAttackPlan {
  const OculumAttackPlan(
    this.targetId,
    this.choiceId,
    this.reason, {
    this.additionalTargetIds = const [],
    this.element = 'fisico',
    this.mapRange,
    this.nonLethal,
  });
  final OculumMapRange? mapRange;

  /// Null when damage intent does not apply or a rule overrides it.
  final bool? nonLethal;
  final String targetId, choiceId, reason;
  final List<String> additionalTargetIds;
  final String element;
  List<String> get targetIds => [targetId, ...additionalTargetIds];
}

/// A forecast can be exact or intentionally approximate.  A hidden estimate
/// still carries a short explanation, but never a percentage or enemy value.
class OculumAttackChanceEstimate {
  const OculumAttackChanceEstimate(
    this.forecast, {
    this.approximate = false,
    this.hiddenReason = '',
  });
  const OculumAttackChanceEstimate.hidden(this.hiddenReason)
    : forecast = null,
      approximate = false;

  final OculumAttackForecast? forecast;
  final bool approximate;
  final String hiddenReason;
}

/// Exact enumeration of supplied roll totals; callers decide which information
/// is public and which modifiers can legitimately be included in an estimate.
double oculumOpposedRollChance(List<int> attack, List<int> defense) {
  if (attack.isEmpty || defense.isEmpty) throw ArgumentError('Empty rolls');
  var wins = 0;
  for (final a in attack) {
    for (final d in defense) {
      if (a > d) wins++;
    }
  }
  return wins * 100 / (attack.length * defense.length);
}

/// The caller owns the choice. A locked rule may be probabilistic, so its
/// explanation replaces the toggle instead of suggesting a guaranteed result.
class OculumDamageModeControl extends StatelessWidget {
  const OculumDamageModeControl({
    super.key,
    required this.nonLethal,
    required this.onChanged,
    required this.label,
    this.lock,
    this.english = false,
  });

  final bool nonLethal;
  final ValueChanged<bool> onChanged;
  final String label;
  final String? lock;
  final bool english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lethalLabel = english ? 'Lethal' : 'Letale';
    final safeLabel = english ? 'Non-lethal' : 'Non letale';
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelLarge),
          if (lock case final reason?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 18,
                    color: theme.colorScheme.primary,
                    semanticLabel: english ? 'Locked' : 'Bloccato',
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      reason.trim().isNotEmpty
                          ? reason
                          : nonLethal
                          ? safeLabel
                          : lethalLabel,
                    ),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final safe in const [false, true])
                  ChoiceChip(
                    label: Text(safe ? safeLabel : lethalLabel),
                    selected: nonLethal == safe,
                    showCheckmark: true,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (selected) {
                      if (selected && safe != nonLethal) onChanged(safe);
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class OculumAttackPlanner extends StatefulWidget {
  const OculumAttackPlanner({
    super.key,
    required this.targets,
    required this.choices,
    required this.chance,
    this.targetColors = const {},
    this.initialTarget,
    this.initialChoice = 'vc',
    this.minimumTargets = 1,
    this.maximumTargets = 1,
    this.distinctTargets = false,
    this.comparisonRule,
    this.elements = const [],
    this.initialElement = 'fisico',
    this.availableForTarget,
    this.knowledgeRevision,
    this.mapDistances,
    this.mapRevision,
    this.skillRange,
    this.abilitySummary,
    this.initialNonLethal,
    this.damageModeLock,
    this.damageModeEnglish = false,
  });
  final Map<String, double> Function(Set<String>)? mapDistances;
  final Listenable? mapRevision;
  final String? skillRange;
  final String? abilitySummary;
  final bool? initialNonLethal;
  final String? damageModeLock;
  final bool damageModeEnglish;
  final Map<String, String> targets;
  final Map<String, Color> targetColors;
  final List<OculumAttackChoice> choices;
  final OculumAttackChanceEstimate? Function(
    String target,
    OculumAttackChoice choice,
  )
  chance;
  final String? initialTarget;
  final String initialChoice;
  final int minimumTargets, maximumTargets;
  final bool distinctTargets;
  final String? comparisonRule;
  final List<OculumCombatElement> elements;
  final String initialElement;
  final bool Function(String target, OculumAttackChoice choice)?
  availableForTarget;
  final Listenable? knowledgeRevision;
  @override
  State<OculumAttackPlanner> createState() => _OculumAttackPlannerState();
}

class _OculumAttackPlannerState extends State<OculumAttackPlanner> {
  bool? _draftNonLethal;

  bool? get _damageMode =>
      widget.initialNonLethal == null || widget.damageModeLock != null
      ? null
      : _draftNonLethal ?? widget.initialNonLethal;

  late String target = widget.targets.containsKey(widget.initialTarget)
      ? widget.initialTarget!
      : widget.targets.keys.firstOrNull ?? '';
  late String choice =
      widget.choices.any((option) => option.id == widget.initialChoice)
      ? widget.initialChoice
      : 'vc';
  late String element =
      widget.elements.any((option) => option.id == widget.initialElement)
      ? widget.initialElement
      : widget.elements.firstOrNull?.id ?? 'fisico';
  late final Set<String> visible =
      widget.choices
          .where(
            (option) => const {
              'vc',
              'schianto',
              'forza',
              'riflessi',
              'manifestazione_potere',
            }.contains(option.id),
          )
          .map((option) => option.id)
          .toSet()
        ..addAll(
          widget.choices
              .where((option) => option.featured)
              .map((option) => option.id),
        )
        ..add(choice);
  final reason = TextEditingController();
  final extraTargets = <String>[];
  OculumMapRange? chosenRange;

  MapEntry<String, double>? get farthest {
    final distances = widget.mapDistances?.call({target, ...extraTargets});
    if (distances == null || distances.isEmpty) return null;
    return distances.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  OculumMapRange? bandFor(MapEntry<String, double>? far) =>
      far == null || widget.skillRange != null
      ? null
      : chosenRange ?? OculumMapRange.forDistance(far.value);

  bool get beyondRange {
    final far = farthest;
    return far != null && bandFor(far)?.reaches(far.value) == false;
  }

  Widget rangeControls(MapEntry<String, double> far) {
    final band = bandFor(far);
    final shortfall = far.value - (band?.metres ?? far.value);
    final label = extraTargets.isEmpty ? 'Distanza' : widget.targets[far.key];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text('$label · ${far.value.toStringAsFixed(1)} m'),
        if (band != null)
          Wrap(
            spacing: 6,
            children: [
              for (final option in OculumMapRange.values)
                ChoiceChip(
                  key: ValueKey('attack-range-${option.metres}'),
                  label: Text('${option.label} · ${option.metres} m'),
                  selected: band == option,
                  onSelected: (_) => setState(() => chosenRange = option),
                ),
            ],
          )
        else
          Text(widget.skillRange!),
        if (shortfall > 1e-9)
          Text(
            'Fuori gittata · mancano ${((shortfall * 10 - 1e-8).ceil() / 10).toStringAsFixed(1)} m',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    widget.knowledgeRevision?.addListener(_knowledgeChanged);
    widget.mapRevision?.addListener(_knowledgeChanged);
  }

  @override
  void didUpdateWidget(covariant OculumAttackPlanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialNonLethal != widget.initialNonLethal ||
        oldWidget.damageModeLock != widget.damageModeLock) {
      _draftNonLethal = null;
    }
    if (oldWidget.mapRevision != widget.mapRevision) {
      oldWidget.mapRevision?.removeListener(_knowledgeChanged);
      widget.mapRevision?.addListener(_knowledgeChanged);
    }
    if (oldWidget.knowledgeRevision != widget.knowledgeRevision) {
      oldWidget.knowledgeRevision?.removeListener(_knowledgeChanged);
      widget.knowledgeRevision?.addListener(_knowledgeChanged);
    }
  }

  void _knowledgeChanged() {
    if (mounted) setState(() {});
  }

  Future<void> chooseElement() async {
    if (widget.elements.isEmpty) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Elemento dell’attacco'),
        content: SizedBox(
          width: 360,
          height: MediaQuery.sizeOf(dialog).height * .6,
          child: ListView.builder(
            itemCount: widget.elements.length,
            itemBuilder: (context, index) {
              final option = widget.elements[index];
              return ListTile(
                leading: Icon(Icons.circle, color: option.color, size: 16),
                title: Text(option.name),
                selected: option.id == element,
                onTap: () => Navigator.pop(dialog, option.id),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    if (mounted && selected != null) setState(() => element = selected);
  }

  List<String> completedExtraTargets() {
    if (widget.distinctTargets) return List.of(extraTargets);
    final result = [target, ...extraTargets];
    final selected = result.toSet().toList();
    final random = Random();
    while (result.length < widget.minimumTargets && selected.isNotEmpty) {
      result.add(selected[random.nextInt(selected.length)]);
    }
    return result.skip(1).toList();
  }

  bool targetAllowsSelectedChoice(String targetId) {
    final option = widget.choices
        .where((candidate) => candidate.id == choice)
        .firstOrNull;
    return option == null ||
        (widget.availableForTarget?.call(targetId, option) ?? true);
  }

  Future<void> addChoice() async {
    final hidden = widget.choices
        .where(
          (option) =>
              !visible.contains(option.id) &&
              (widget.availableForTarget?.call(target, option) ?? true),
        )
        .toList();
    final selected = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Aggiungi tiro alternativo'),
        children: [
          for (final option in hidden)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, option.id),
              child: Text(
                '${option.name} +${option.bonus}',
                style: TextStyle(color: option.color),
              ),
            ),
        ],
      ),
    );
    if (mounted && selected != null) setState(() => visible.add(selected));
  }

  @override
  void dispose() {
    widget.knowledgeRevision?.removeListener(_knowledgeChanged);
    widget.mapRevision?.removeListener(_knowledgeChanged);
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Attacco · bersaglio e tiro'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.abilitySummary != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(widget.abilitySummary!),
              ),
            if (widget.initialNonLethal case final initial?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OculumDamageModeControl(
                  label: widget.damageModeEnglish
                      ? 'My attacks'
                      : 'I miei attacchi',
                  english: widget.damageModeEnglish,
                  nonLethal: _damageMode ?? initial,
                  lock: widget.damageModeLock,
                  onChanged: (safe) {
                    if (mounted && _damageMode != null) {
                      setState(() => _draftNonLethal = safe);
                    }
                  },
                ),
              ),
            if (widget.elements.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: chooseElement,
                  icon: Icon(
                    Icons.water_drop_outlined,
                    color: widget.elements
                        .firstWhere((option) => option.id == element)
                        .color,
                  ),
                  label: Text(
                    'Elemento · ${widget.elements.firstWhere((option) => option.id == element).name}',
                    style: TextStyle(
                      color: widget.elements
                          .firstWhere((option) => option.id == element)
                          .color,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: target.isEmpty ? null : target,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Bersaglio nella turnistica',
              ),
              items: [
                for (final e in widget.targets.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Text(
                      e.value,
                      style: TextStyle(color: widget.targetColors[e.key]),
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    target = value;
                    extraTargets.removeWhere((id) => id == value);
                    if (choice == 'precisione_punto_debole') choice = 'vc';
                  });
                }
              },
            ),
            if (farthest case final far?) rangeControls(far),
            if (widget.maximumTargets > 1) ...[
              if (!widget.distinctTargets)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Colpi sul bersaglio: ${1 + extraTargets.where((id) => id == target).length}',
                      ),
                    ),
                    IconButton(
                      tooltip: 'Ripeti sul bersaglio',
                      onPressed: 1 + extraTargets.length < widget.maximumTargets
                          ? () => setState(() => extraTargets.add(target))
                          : null,
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: 'Rimuovi colpo ripetuto',
                      onPressed: extraTargets.contains(target)
                          ? () => setState(() => extraTargets.remove(target))
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                  ],
                ),
              if (1 + extraTargets.length < widget.minimumTargets)
                Text(
                  widget.distinctTargets
                      ? 'Seleziona almeno ${widget.minimumTargets} bersagli distinti.'
                      : 'I colpi rimanenti saranno distribuiti casualmente fra i bersagli selezionati.',
                ),
              Text(
                'Bersagli: ${1 + extraTargets.length} · minimo ${widget.minimumTargets}, massimo ${widget.maximumTargets}',
              ),
              for (final entry in widget.targets.entries.where(
                (e) => e.key != target,
              ))
                CheckboxListTile(
                  dense: true,
                  title: Text(
                    entry.value,
                    style: TextStyle(color: widget.targetColors[entry.key]),
                  ),
                  value: extraTargets.contains(entry.key),
                  onChanged:
                      targetAllowsSelectedChoice(entry.key) &&
                          (extraTargets.contains(entry.key) ||
                              1 + extraTargets.length < widget.maximumTargets)
                      ? (checked) => setState(() {
                          if (checked == true) {
                            extraTargets.add(entry.key);
                          } else {
                            extraTargets.remove(entry.key);
                          }
                        })
                      : null,
                ),
            ],
            const SizedBox(height: 12),
            Text(
              widget.comparisonRule ??
                  'VC è il tiro di attacco ordinario. Per un tiro alternativo descrivi l’attacco a voce al Master; non serve scriverlo.',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed:
                    widget.choices.any((option) => !visible.contains(option.id))
                    ? addChoice
                    : null,
                icon: const Icon(Icons.add),
                label: const Text('Aggiungi tiro'),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in widget.choices.where(
                    (option) =>
                        visible.contains(option.id) &&
                        (widget.availableForTarget?.call(target, option) ??
                            true),
                  ))
                    Builder(
                      builder: (_) {
                        final estimate = widget.chance(target, option);
                        final chance = estimate?.forecast;
                        final color =
                            option.color ??
                            Theme.of(context).colorScheme.primary;
                        return SizedBox(
                          width: constraints.maxWidth < 300
                              ? constraints.maxWidth
                              : (constraints.maxWidth - 8) / 2,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color.withValues(
                                alpha: choice == option.id ? .16 : .05,
                              ),
                              border: Border.all(
                                color: color.withValues(
                                  alpha: choice == option.id ? 1 : .5,
                                ),
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () =>
                                            setState(() => choice = option.id),
                                        style: TextButton.styleFrom(
                                          foregroundColor: color,
                                          minimumSize: const Size(0, 48),
                                        ),
                                        child: Text(
                                          '${option.name} ${option.bonus >= 0 ? '+' : ''}${option.bonus}',
                                        ),
                                      ),
                                    ),
                                    if (option.id != 'vc')
                                      IconButton(
                                        tooltip: 'Rimuovi ${option.name}',
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          size: 18,
                                        ),
                                        color: color,
                                        onPressed: () => setState(() {
                                          visible.remove(option.id);
                                          if (choice == option.id) {
                                            choice = 'vc';
                                          }
                                        }),
                                      ),
                                  ],
                                ),
                                if (chance != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      8,
                                      0,
                                      8,
                                      8,
                                    ),
                                    child: Text(
                                      '${estimate!.approximate ? 'Stima approssimata' : 'Stima Percezione'} contro CM · evitato ${chance.avoided.toStringAsFixed(1)}% · ridotto ${chance.reduced.toStringAsFixed(1)}% · pieno ${chance.full.toStringAsFixed(1)}%',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ),
                                if (chance == null &&
                                    estimate != null &&
                                    estimate.hiddenReason.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      8,
                                      0,
                                      8,
                                      8,
                                    ),
                                    child: Text(
                                      estimate.hiddenReason,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            if (choice != 'vc')
              TextField(
                key: const ValueKey('attack-reason'),
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Nota al Master (facoltativa)',
                  helperText: 'Puoi descrivere l’attacco a voce.',
                ),
                onChanged: (_) => setState(() {}),
              ),
            const SizedBox(height: 8),
            if (widget.comparisonRule == null)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Regole del confronto'),
                children: [
                  const Text(
                    'Quasi riuscito se superi la difesa di 1–6 in Facile, 1–5 in Medio, 1–3 in Difficile. In Oculum: attacco pari alla difesa o inferiore di 1. In questi casi Difesa ×1,5 e durata degli effetti dimezzata, minimo 0. Attacco doppio: bonus critico ×2 e Fragilità. Difesa doppia: reazione critica gratuita.',
                  ),
                  const Text(
                    'Le stime usano solo i modificatori noti: non includono reazioni, spese future, dadi speciali o decisioni del Master.',
                  ),
                ],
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
        style: oculumFightActionStyle(),
        onPressed:
            target.isEmpty ||
                beyondRange ||
                !widget.choices.any((c) => c.id == choice) ||
                (widget.distinctTargets &&
                    1 + extraTargets.length < widget.minimumTargets)
            ? null
            : () => Navigator.pop(
                context,
                OculumAttackPlan(
                  target,
                  choice,
                  choice == 'vc' ? '' : reason.text.trim(),
                  additionalTargetIds: completedExtraTargets(),
                  element: element,
                  mapRange: bandFor(farthest),
                  nonLethal: _damageMode,
                ),
              ),
        child: const Text('Dichiara e tira'),
      ),
    ],
  );
}
