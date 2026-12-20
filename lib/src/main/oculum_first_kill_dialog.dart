part of '../../main.dart';

class _FirstKillDialog extends StatefulWidget {
  const _FirstKillDialog(this.draft);
  final Map<String, dynamic> draft;

  @override
  State<_FirstKillDialog> createState() => _FirstKillDialogState();
}

class _FirstKillDialogState extends State<_FirstKillDialog> {
  late final deaths = _firstKillRows(widget.draft['deaths']);
  late final events = _firstKillRows(widget.draft['events']);
  late final uncertain = widget.draft['uncertainOrder'] == true;
  late final selected = <int>{
    if (!uncertain || deaths.length == 1)
      for (var i = 0; i < deaths.length; i++) i,
  };
  final killers = <int, String>{};
  final helpers = <String>{};
  int? chosen;
  final edited = <(String, FirstKillCategory), int>{};
  final pending = <(String, FirstKillCategory)>{};

  static const labels = {
    FirstKillCategory.damage: 'Danni',
    FirstKillCategory.heal: 'Cure',
    FirstKillCategory.protection: 'Protezioni',
    FirstKillCategory.attack: 'Buff attacco',
    FirstKillCategory.debuff: 'Debuff',
  };

  int selectionRevision = 0;
  void reset() {
    selectionRevision++;
    chosen = null;
    helpers.clear();
    edited.clear();
  }

  Map<String, dynamic> roster(int i) => _firstKillMap(deaths[i]['actors']);
  String? killer(int i) {
    final tag = killers[i] ?? deaths[i]['killer'];
    return tag is String && roster(i).containsKey(tag) ? tag : null;
  }

  // Reductions without a measured amount are presented for review only.
  // Never infer prevented damage from the face value of a defensive bonus.
  Map<(String, FirstKillCategory), int> totals(
    int i,
    Map<String, dynamic> allies,
  ) {
    final result = <(String, FirstKillCategory), int>{};
    pending.clear();
    for (final e in events) {
      final actor = e['tag'];
      if (actor is! String ||
          !allies.containsKey(actor) ||
          allies[actor]['team'] != e['team']) {
        continue;
      }
      final category = FirstKillCategory.values.asNameMap()[e['kind']];
      if (category == null ||
          category != FirstKillCategory.heal &&
              e['enemy'] != deaths[i]['enemy']) {
        continue;
      }
      final key = (actor, category);
      if (e['check'] == true) pending.add(key);
      if (e['amount'] is int && e['amount'] > 0) {
        result[key] = (result[key] ?? 0) + (e['amount'] as int);
      }
    }
    return result..addAll(edited);
  }

  Widget victim(int i) {
    final d = deaths[i], actors = roster(i);
    final who = killer(i);
    final label =
        '${d['name']} · Grado ${oculumExperienceGradeLabel(d['grade'])}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (uncertain && deaths.length > 1)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(label),
            value: selected.contains(i),
            onChanged: (on) => setState(() {
              reset();
              if (on == true) {
                selected.add(i);
              } else {
                selected.remove(i);
              }
            }),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        // Reserve room for the floating label even when the victim wraps.
        if (selected.contains(i)) const SizedBox(height: 16),
        if (selected.contains(i))
          DropdownButtonFormField<String>(
            key: ValueKey('first-kill-source-$i'),
            isExpanded: true,
            initialValue: who,
            decoration: const InputDecoration(
              labelText: 'Uccisore o PG di origine',
            ),
            items: [
              for (final e in actors.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(
                    '${e.value['name']}${e.value['initiative'] != null ? ' · Ini ${e.value['initiative']}' : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (actor) {
              if (actor == null) return;
              setState(() {
                reset();
                killers[i] = actor;
              });
            },
          ),
      ],
    );
  }

  Widget row(
    String actor,
    Map profile,
    Map<(String, FirstKillCategory), int> values,
  ) {
    int amount(FirstKillCategory category) => values[(actor, category)] ?? 0;
    final summary = [
      for (final c in FirstKillCategory.values)
        if (amount(c) > 0) '${labels[c]} ${amount(c)}',
      for (final c in FirstKillCategory.values)
        if (pending.contains((actor, c)) && !edited.containsKey((actor, c)))
          '${labels[c]} da verificare',
    ];
    return ExpansionTile(
      key: ValueKey('first-kill-helper-$actor'),
      tilePadding: EdgeInsets.zero,
      title: Text('${profile['name']}'),
      subtitle: Text(
        summary.isEmpty ? 'Nessun contributo registrato' : summary.join(' · '),
      ),
      children: [
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 16,
          children: [
            for (final category in FirstKillCategory.values)
              SizedBox(
                width: 126,
                child: TextFormField(
                  key: ValueKey('first-kill-${category.name}-$actor'),
                  initialValue: '${amount(category)}',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                    labelText: labels[category],
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (s) => setState(() {
                    edited[(actor, category)] = int.tryParse(s) ?? 0;
                    helpers.clear();
                  }),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final grade = selected.fold<int>(
      -1,
      (v, i) => max(v, deaths[i]['grade'] as int),
    );
    var candidates = selected
        .where((i) => deaths[i]['grade'] == grade)
        .toList();
    final complete =
        candidates.isNotEmpty && candidates.every((i) => killer(i) != null);
    int? initiative(int i) => roster(i)[killer(i)]?['initiative'] as int?;
    if (complete && candidates.every((i) => initiative(i) != null)) {
      final highest = candidates.map((i) => initiative(i)!).reduce(max);
      candidates = candidates.where((i) => initiative(i) == highest).toList();
    }
    final winner = !complete
        ? null
        : candidates.length == 1
        ? candidates.single
        : chosen;
    final allies = winner == null ? <String, dynamic>{} : roster(winner);
    if (winner != null) {
      final team = allies[killer(winner)]['team'];
      allies.removeWhere((_, p) => p['team'] != team);
    }
    final values = winner == null
        ? <(String, FirstKillCategory), int>{}
        : totals(winner, allies);
    final receipt = 'first:${widget.draft['settlement']}:$winner';
    final plan = winner == null
        ? null
        : oculumFirstKillPlan(
            confirmedDeaths: [
              (
                receipt: receipt,
                order: 1,
                enemy: deaths[winner]['enemy'] as String,
                killer: killer(winner)!,
                grade: grade,
              ),
            ],
            contributions: [
              for (final e in values.entries)
                if (allies.containsKey(e.key.$1) && e.value > 0)
                  (
                    receipt: e.key.$2.name,
                    order: 1,
                    enemy: deaths[winner]['enemy'] as String,
                    helper: e.key.$1,
                    category: e.key.$2,
                    amount: e.value,
                  ),
            ],
            selectedHelpers: helpers,
          );
    final canConfirm =
        plan != null && plan.review == null && plan.actors.isNotEmpty;
    return AlertDialog(
      title: const Text('Prima morte nemica'),
      content: SizedBox(
        width: 510,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${widget.draft['name']} · un solo premio aggiuntivo'),
              if (uncertain)
                const Text(
                  'Ordine incompleto. Indica la prima morte e selezionane più di una solo se simultanee. Verifica gli aiuti al momento della morte.',
                ),
              for (var i = 0; i < deaths.length; i++) victim(i),
              if (complete && candidates.length > 1) ...[
                const Text(
                  'Grado e iniziativa non distinguono le morti. Conferma quella da premiare.',
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final i in candidates)
                      ChoiceChip(
                        label: Text('${deaths[i]['name']}'),
                        selected: chosen == i,
                        onSelected: (_) => setState(() {
                          reset();
                          chosen = i;
                        }),
                      ),
                  ],
                ),
              ],
              if (winner != null && plan != null) ...[
                const Divider(),
                Text(
                  'Aiuti contro ${deaths[winner]['name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Text(
                  'Apri un nome per verificare i totali fino alla morte, incluso il colpo finale. Conta Vita, Vita temporanea e scudi persi, cure effettive e danni impediti per altri. Conta ogni buff o debuff utile una volta per bersaglio.',
                ),
                for (final e in allies.entries)
                  KeyedSubtree(
                    key: ValueKey((selectionRevision, e.key)),
                    child: row(e.key, e.value, values),
                  ),
                if (plan.review == FirstKillReview.helperTie) ...[
                  Text(
                    'Parità di quote e categorie. Scegli ${plan.places} fra gli aiutanti.',
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final tag in plan.tiedHelpers)
                        FilterChip(
                          label: Text('${allies[tag]['name']}'),
                          selected: helpers.contains(tag),
                          onSelected: (on) => setState(() {
                            if (on) {
                              helpers.add(tag);
                            } else {
                              helpers.remove(tag);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                if (canConfirm) ...[
                  Text(
                    'Premiati · ${plan.actors.map((id) => allies[id]['name']).join(', ')}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Ciascuno riceve ${oculumFirstKillExperience(grade)} EXP e ${oculumFirstKillPool(grade)} EXP da dividere fra i propri sottotratti usati.',
                  ),
                  if (helpers.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(helpers.clear),
                      child: const Text('Ripeti spareggio'),
                    ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Più tardi'),
        ),
        FilledButton(
          key: const ValueKey('first-kill-confirm'),
          onPressed: !canConfirm
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                  'version': 1,
                  'campaign': widget.draft['campaign'],
                  'death': receipt,
                  'grade': grade,
                  'actors': plan.actors,
                  'fights': widget.draft['fights'],
                  'instances': {
                    for (final tag in plan.actors) tag: allies[tag]['fight'],
                  },
                }),
          child: const Text('Conferma premio'),
        ),
      ],
    );
  }
}
