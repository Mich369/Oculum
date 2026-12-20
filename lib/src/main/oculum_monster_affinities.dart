part of '../../main.dart';

enum _SpeciesEffect {
  resistance('Resistenze', 'Resistances', Icons.shield_outlined, 0xff85c9ff),
  weakness('Debolezze', 'Weaknesses', Icons.flash_on_outlined, 0xffffa38c),
  immunity('Immunità', 'Immunity', Icons.block_outlined, 0xffdbc3ff),
  healing('Rigenerazione', 'Regeneration', Icons.healing, 0xff8fe4bd);

  const _SpeciesEffect(this.it, this.en, this.icon, this.ink);
  final String it, en;
  final IconData icon;
  final int ink;

  static _SpeciesEffect? from(double multiplier) => switch (multiplier) {
    < 0 => healing,
    0 => immunity,
    < 1 => resistance,
    > 1 => weakness,
    _ => null,
  };
}

extension _OculumMonsterAffinities on _OculumHomePageState {
  // A modal lives above the page that receives role and campaign updates.
  // Check its original scope on rendered frames, including setState-only
  // changes. This callback neither schedules extra frames nor starts a timer.
  Future<void> _showSpeciesDialog({
    required bool Function() permitted,
    required WidgetBuilder builder,
  }) async {
    if (!mounted || !permitted()) return;
    Object scope() => (
      activeCampaignId,
      permissionScope,
      realtimeService,
      realtimeLocalRole(),
      haPermessiMaster,
      OculumAuthService.instance.state.userId,
    );
    final original = scope();
    bool valid() => mounted && scope() == original && permitted();
    ModalRoute<dynamic>? route;
    var closed = false;
    void check(Duration _) {
      final current = route;
      if (closed || current == null || !current.isActive) return;
      if (!valid()) {
        current.navigator?.removeRoute(current);
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback(check);
    }

    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) {
          if (route == null) {
            route = ModalRoute.of(dialog);
            WidgetsBinding.instance.addPostFrameCallback(check);
          }
          return ListenableBuilder(
            listenable: combatKnowledgeRevision,
            builder: (context, _) =>
                valid() ? builder(context) : const SizedBox.shrink(),
          );
        },
      );
    } finally {
      closed = true;
    }
  }

  // Show catalogue values only. A shared sheet can contain private modifiers
  // and a different set of equipment, temporary effects or percentage edits.
  Widget _speciesSummary(MonsterBookEntry monster) {
    final groups = <_SpeciesEffect, List<Widget>>{};
    final entries = oculumMonsterResolvedDamagePresets(monster);
    for (final entry in entries.entries) {
      final preset = modificatoreDannoDaNome(entry.value);
      final kind = _SpeciesEffect.from(preset.multiplier);
      if (kind == null) continue;
      // Catalogue labels must not depend on the open character's formulas.
      final label = linguaInglese
          ? oculumElementDisplayEn(entry.key)
          : oculumElementDisplayIt(entry.key);
      final element = label == entry.key
          ? systemMonsterReadableId(label)
          : label;
      final percent = ((preset.multiplier - 1).abs() * 100).round();
      final heal = (-preset.multiplier * 100).round();
      final amount = switch (kind) {
        _SpeciesEffect.resistance => '−$percent%',
        _SpeciesEffect.weakness => '+$percent%',
        _SpeciesEffect.immunity => '−100%',
        _SpeciesEffect.healing => t('cura $heal%', 'heal $heal%'),
      };
      final description = linguaInglese
          ? preset.descriptionEn
          : preset.descriptionIt;
      final color = Color(kind.ink);
      (groups[kind] ??= []).add(
        Semantics(
          key: ValueKey('species-affinity-${entry.key}'),
          container: true,
          label: '$element. $description',
          excludeSemantics: true,
          child: Tooltip(
            message: description,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xff101c27),
                border: Border.all(color: color.withValues(alpha: .42)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TooltipVisibility(
                      visible: false,
                      child: OculumElementSigil(
                        elementId: entry.key,
                        color: elementColor(entry.key),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          text: '$element  ',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          children: [
                            TextSpan(
                              text: amount,
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Column(
      key: const ValueKey('species-affinities'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          groups.isEmpty
              ? t(
                  'La specie subisce danni normali da tutti gli elementi.',
                  'This species takes normal damage from all elements.',
                )
              : t(
                  'Le percentuali indicano come cambia il danno base. La scheda e gli effetti attivi possono modificare questi valori.',
                  'Changes to damage taken by this species. Its sheet and active effects may alter these values.',
                ),
          style: const TextStyle(
            fontSize: 12,
            height: 1.35,
            color: Color(0xffc7cfda),
          ),
        ),
        for (final group in _SpeciesEffect.values)
          if (groups[group] case final badges?) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 5),
              child: Row(
                children: [
                  Icon(group.icon, color: Color(group.ink), size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t(group.it, group.en),
                      style: TextStyle(
                        color: Color(group.ink),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Wrap(spacing: 6, runSpacing: 6, children: badges),
          ],
      ],
    );
  }

  Widget _speciesFold(MonsterBookEntry monster) => ExpansionTile(
    key: ValueKey('species-affinities-${monster.id}'),
    tilePadding: const EdgeInsets.symmetric(horizontal: 12),
    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    dense: true,
    leading: const Icon(Icons.shield_outlined, size: 20),
    title: Text(t('Affinità di specie', 'Species affinities')),
    children: [Builder(builder: (_) => _speciesSummary(monster))],
  );
}
