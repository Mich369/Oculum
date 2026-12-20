part of '../../main.dart';

const _oculumPerMadness = 4;

/// [investment] is the normalised cost of one activation, including extras.
/// Effects and Mastery keep that investment. Only this debit touches wallets.
/// Invalidated consent never silently falls back to spending more Oculum.
Map<String, int>? oculumRiteIllnessDebit(
  Map<String, int> investment,
  int states,
) {
  final oculum = investment['oculum'] ?? 0;
  if (states < 0 ||
      states > oculum ~/ _oculumPerMadness ||
      investment.values.any((n) => n < 0)) {
    return null;
  }
  final remainder = oculum - states * _oculumPerMadness;
  return {
    for (final entry in investment.entries)
      if (entry.key != 'oculum' && entry.value > 0) entry.key: entry.value,
    if (remainder > 0) 'oculum': remainder,
    if (states > 0) 'follia': (investment['follia'] ?? 0) + states,
  };
}

/// One instance per confirmation dialog. Never persisted, reused by a later
/// cast, attached to a target, or inferred from a shortage of Oculum.
class _IllnessChoice {
  _IllnessChoice(this.art, this.stillCurrent);
  final CharacterArt art;
  final bool Function() stillCurrent;
  int states = 0;

  Map<String, int>? debit(Map<String, int> investment) =>
      stillCurrent() && art.inUso && art.sbloccata && oculumRiteIsIllness(art)
      ? oculumRiteIllnessDebit(investment, states)
      : null;
}

extension _RiteIllnessPayment on _OculumHomePageState {
  _IllnessChoice? _illnessChoice(CharacterArt art) {
    if (!oculumRiteIsIllness(art)) return null;
    final sheet = currentSheetScrollId();
    final encounter = onlineCombatEncounterId;
    final owner = _eivaRoute;
    final fight = owner is _EivaFightRoute ? owner : null;
    return _IllnessChoice(
      art,
      () =>
          mounted &&
          sheet == currentSheetScrollId() &&
          encounter == onlineCombatEncounterId &&
          arti.contains(art) &&
          (fight == null ||
              (identical(_eivaRoute, fight) &&
                  fight.isActive &&
                  !fight.panels.closed &&
                  _eivaSheetEditable(fight.anchor) &&
                  _eivaAnchor(fight.anchor.encounter) == fight.anchor)),
    );
  }

  String _illnessReceipt(Map<String, int> debit) => debit.entries
      .map(
        (entry) =>
            '${oculumArtSkillCostResourceLabel(entry.key, english: linguaInglese)} −${entry.value}',
      )
      .join(' · ');

  // The range the player may edit is wider than what they have agreed to pay.
  // Consent and the resulting debit are checked separately before charging.
  int _illnessCeiling(String resource, int available) {
    final parts = resource.split('+');
    if (!parts.contains('oculum')) return available;
    var limit =
        artSkillCostResourceAvailable('oculum') +
        _oculumPerMadness * artSkillCostResourceAvailable('follia');
    for (final part in parts) {
      if (part != 'oculum') {
        limit = min(limit, artSkillCostResourceAvailable(part));
      }
    }
    return limit;
  }

  bool _illnessBalancesCover(Map<String, int>? debit) =>
      debit != null && _artSkillBalancesCover(debit);

  // The Fight bar checks feasibility only. A slider at 1–8 is payable at 4
  // with a single state and an empty Oculum pool. Check at most three points
  // above the minimum, even for an unbounded editor formula.
  bool _illnessAffordable(
    Map<String, int> payments,
    OculumSkillCost cost, {
    bool tearSplit = false,
  }) {
    final base = normalizedArtSkillPayments(payments);
    final ranges = <String, int>{};
    for (final item in [cost, ...cost.additionalCosts]) {
      final resource = oculumNormalizeArtSkillCostResource(item.resource);
      if (item.variable && resource.split('+').contains('oculum')) {
        ranges[resource] =
            (ranges[resource] ?? 0) + max(0, item.maximum - item.minimum);
      }
    }
    if (tearSplit) {
      final freeObser = max(
        0,
        artSkillCostResourceAvailable('obser') - (base['obser'] ?? 0),
      );
      final required = max(0, cost.minimum - freeObser);
      base['oculum'] = (base['oculum'] ?? 0) + required;
      ranges['oculum'] =
          (ranges['oculum'] ?? 0) + max(0, cost.maximum - required);
    }
    bool check(Map<String, int> investment) {
      final oculum = investment['oculum'] ?? 0;
      final missing = max(0, oculum - artSkillCostResourceAvailable('oculum'));
      final needed = (missing + _oculumPerMadness - 1) ~/ _oculumPerMadness;
      return _illnessBalancesCover(oculumRiteIllnessDebit(investment, needed));
    }

    if (check(base)) return true;
    final options = ranges.entries.toList();
    bool tryIncrease(int start, int left, Map<String, int> amount) {
      if (left == 0) return check(amount);
      for (var i = start; i < options.length; i++) {
        final extra = options[i];
        for (var n = 1; n <= min(extra.value, left); n++) {
          final next = Map.of(amount);
          for (final key in extra.key.split('+')) {
            next[key] = (next[key] ?? 0) + n;
          }
          if (tryIncrease(i + 1, left - n, next)) return true;
        }
      }
      return false;
    }

    final nextGroup = -(base['oculum'] ?? 0) % _oculumPerMadness;
    return nextGroup > 0 && tryIncrease(0, nextGroup, base);
  }

  Widget _illnessControl(
    _IllnessChoice choice,
    Map<String, int> investment,
    StateSetter update, {
    bool canRaiseOculum = false,
  }) {
    final amount = investment['oculum'] ?? 0;
    final free = max(
      0,
      artSkillCostResourceAvailable('follia') - (investment['follia'] ?? 0),
    );
    if (choice.states == 0 &&
        (free == 0 || amount < _oculumPerMadness && !canRaiseOculum)) {
      return const SizedBox.shrink();
    }
    final limit = min(free, amount ~/ _oculumPerMadness);
    final debit = choice.debit(investment);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Follia facoltativa · 1 stato vale $_oculumPerMadness Oculum',
              'Optional Madness · 1 state covers $_oculumPerMadness Oculum',
            ),
            style: TextStyle(color: tertiaryColor, fontWeight: FontWeight.bold),
          ),
          Row(
            children: [
              IconButton(
                key: const ValueKey('rite.illness.remove'),
                tooltip: t('Usa meno Follia', 'Use less Madness'),
                onPressed: choice.states > 0
                    ? () => update(() => choice.states--)
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Expanded(
                child: Text(
                  t(
                    'Stati scelti ${choice.states} / $limit',
                    'Selected states ${choice.states} / $limit',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                key: const ValueKey('rite.illness.add'),
                tooltip: t('Usa uno stato di Follia', 'Use one Madness state'),
                onPressed: choice.states < limit
                    ? () => update(() => choice.states++)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          if (debit == null || choice.states > free)
            Text(
              t(
                'Riduci la Follia selezionata.',
                'Reduce the selected Madness.',
              ),
            )
          else if (amount < _oculumPerMadness)
            Text(
              t(
                'Seleziona almeno $_oculumPerMadness Oculum.',
                'Select at least $_oculumPerMadness Oculum.',
              ),
            )
          else
            Text(
              _illnessReceipt(debit),
              key: const ValueKey('rite.illness.debit'),
            ),
        ],
      ),
    );
  }
}
