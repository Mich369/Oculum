import 'dart:math' as math;

/// A short, private view of this creature's own exchanges. No sheet, die
/// bonus or saved state enters the model. Rebuild on every decision so a
/// hidden rival, changed roster or restarted encounter is forgotten at once.
class MonsterTactics {
  MonsterTactics._(this.power);

  final int power;
  int get memory => 4 + 9 * power ~/ (power + 180);
  int get repetitions => power >= 220
      ? 2
      : power >= 80
      ? 3
      : 4;
  int _weight(int amount) => (amount * power / (power + 120)).round();
  final _duels = <String, List<_Exchange>>{};

  /// Callers provide only live, visible rivals. Require the exact participant
  /// instances as well as the encounter, even on a reused initiative slot.
  factory MonsterTactics.read({
    required int power,
    required String scope,
    required String encounter,
    required String actor,
    required String instance,
    required Map<String, String> rivals,
    required Iterable<Map> events,
    String Function(String)? normalizeElement,
  }) {
    final result = MonsterTactics._(power.clamp(0, 1000000));
    if (actor.isEmpty || instance.isEmpty || encounter.isEmpty) return result;
    final seen = <(bool, String, String)>{};
    for (final m in events) {
      final id = m['id'];
      final outcome = m['outcome'];
      if (id is! String ||
          id.isEmpty ||
          id.length > 160 ||
          m['status'] != 'resolved' ||
          m['scope'] != scope ||
          m['encounterId'] != encounter ||
          !const {null, 'attack'}.contains(m['kind']) ||
          m['opposedRollDraft'] == true ||
          m['historicalFx'] == true ||
          m['suppressFx'] == true ||
          m['closedForFightRestart'] == true ||
          m['escapeEvent'] == true ||
          m['attack'] is! int ||
          !const {'full', 'reduced', 'avoided'}.contains(outcome)) {
        continue;
      }
      final incoming = m['targetTag'] == actor;
      if (!incoming && m['sourceTag'] != actor) continue;
      final rival = m[incoming ? 'sourceTag' : 'targetTag'];
      if (rival is! String ||
          rival == actor ||
          (rivals[rival] ?? '').isEmpty ||
          m[incoming ? 'targetFightInstance' : 'sourceFightInstance'] !=
              instance ||
          m[incoming ? 'sourceFightInstance' : 'targetFightInstance'] !=
              rivals[rival]) {
        continue;
      }
      final group = m['attackGroupId'];
      final key = group is String && group.isNotEmpty ? group : id;
      if (key.length > 160 || !seen.add((incoming, rival, key))) continue;
      // The order is the order in which the observer received the exchanges.
      // An attack group cannot teach its pattern multiple times at once.
      if (seen.length > 128) seen.remove(seen.first);
      final receipt = m['damageReceipt'];
      bool lost(String field) =>
          receipt is Map && receipt[field] is int && receipt[field] > 0;
      final hit =
          lost('hpLost') ||
          lost('temporaryHpLost') ||
          lost('hpTempLost') ||
          lost('shieldLost') ||
          lost('oculumShieldLost') ||
          lost('tempHpLost');
      // A shield absorbing a hit, an unfinished pawn decision and a
      // missing receipt are not evidence that an element healed a rival.
      final display = m['damageDisplayImpact'];
      final recovered =
          !incoming &&
          !hit &&
          outcome != 'avoided' &&
          m['damage'] is int &&
          m['damage'] > 0 &&
          receipt is Map &&
          receipt['hpLost'] == 0 &&
          receipt['pawnPending'] != true &&
          display is Map &&
          display['hpGained'] is int &&
          display['hpGained'] > 0;
      final defense = m['defenseChoice'];
      final attack = m['choice'];
      final element = m['element'];
      // Keep only the most recent opponents even in a very large fight.
      final duel = result._duels.remove(rival) ?? <_Exchange>[];
      if (result._duels.length >= 16) {
        result._duels.remove(result._duels.keys.first);
      }
      result._duels[rival] = duel;
      duel.add(
        _Exchange(
          incoming,
          outcome == 'avoided' && m['ventusBodyProtected'] != true,
          recovered,
          hit && outcome != 'avoided',
          defense is String && defense.length <= 60 ? defense : '',
          attack is String && attack.length <= 60 ? attack : '',
          element is String && element.isNotEmpty && element.length <= 48
              ? normalizeElement?.call(element) ?? element
              : '',
        ),
      );
      if (duel.length > result.memory) duel.removeAt(0);
    }
    return result;
  }

  int observed(String rival) => _duels[rival]?.length ?? 0;

  // Only consecutive comparable outcomes count. One successful change of
  // tactics immediately breaks an obsolete streak.
  bool _repeat(
    String rival, {
    required bool incoming,
    required bool Function(_Exchange) matches,
  }) {
    final rows = _duels[rival];
    if (rows == null || rows.length < repetitions) return false;
    var n = 0;
    for (final e in rows.reversed) {
      if (e.incoming != incoming) continue;
      if (!matches(e)) return false;
      if (++n >= repetitions) return true;
    }
    return false;
  }

  bool _underPressure(String rival) =>
      _repeat(rival, incoming: true, matches: (e) => e.hit);

  /// Returns a preference, never a modifier to a roll, a cost or a stat.
  /// Only legal candidates from the normal combat engine reach this point.
  ({int score, String reason}) assess({
    required String move,
    required int base,
    required String reason,
    required String target,
    required String stat,
    required int effective,
    required int costPercent,
    required bool urgent,
    required bool another,
    bool finisher = false,
    bool skill = false,
    String element = '',
  }) {
    var bonus = 0;
    var why = reason;
    final pressure = _duels.keys.any(_underPressure);
    final dodged = _repeat(target, incoming: false, matches: (e) => e.avoided);
    if (skill) {
      bonus -= (costPercent.clamp(0, 100) * (urgent ? 9 : 23)) ~/ 100;
      if (move != 'attack') bonus += math.min(18, effective);
    }
    switch (move) {
      case 'guard':
        if (pressure && urgent) {
          bonus += 19;
          why = 'pressione ripetuta, prepara la parata';
        }
      case 'heal':
        if (effective <= 2 && !urgent) bonus -= 42;
        if (target.isNotEmpty && urgent) bonus += 9;
      case 'buff':
        if (pressure &&
            const {
              'difesa',
              'difesa_percentuale',
              'cm',
              'tiro_difesa',
              'scudo',
            }.contains(stat)) {
          bonus += 24;
          why = 'si protegge dopo colpi ripetuti';
        } else if (_duels.keys.any(
              (id) => _repeat(id, incoming: false, matches: (e) => e.avoided),
            ) &&
            const {'vc', 'tiro_attacco'}.contains(stat)) {
          bonus += 25;
          why = 'rinforza il tiro contro le difese ripetute';
        }
      case 'weaken':
        if (dodged &&
            (stat == 'tiro_difesa' ||
                _repeat(
                  target,
                  incoming: false,
                  matches: (e) => e.avoided && e.defense == stat,
                ))) {
          bonus += 39;
          why = 'contrasta la difesa già riuscita più volte';
        } else if (_underPressure(target) &&
            (const {'danni', 'tiro_attacco'}.contains(stat) ||
                _repeat(
                  target,
                  incoming: true,
                  matches: (e) => e.hit && e.attack == stat,
                ))) {
          bonus += 32;
          why = 'indebolisce chi continua a colpire';
        }
      case 'attack':
        if (element.isNotEmpty &&
            element != 'sconosciuto' &&
            _repeat(
              target,
              incoming: false,
              matches: (e) => e.recovered && e.element == element,
            )) {
          // A different element, a different rival or a utility move can
          // still be selected. Never infer a species' unseen resistances.
          return (score: 0, reason: 'ha già ridato Vita al bersaglio');
        }
        if (skill && !finisher) bonus += math.min(25, effective);
        if (!finisher && dodged) {
          bonus -= 30;
        } else if (_underPressure(target)) {
          bonus += 25;
          why = 'ferma la pressione del rivale';
        } else if (_repeat(target, incoming: false, matches: (e) => e.hit)) {
          bonus += 14;
          why = 'insiste sulla breccia già aperta';
        }
    }
    var score = base + _weight(bonus);
    if (another && (move == 'attack' || move == 'weaken')) {
      // A contested move pauses for the defender. Prefer the instant one
      // first, then reassess with the remaining reaction and resources.
      score = math.min(88, score);
    }
    return (score: score, reason: why);
  }

  /// Pick from the defender's actual available rolls. Failed repetitions
  /// justify a change only between comparable values, never a free reroll.
  String? defense(
    Map<String, int> available, {
    required String rival,
    required String attack,
    required String element,
  }) {
    String? best;
    var score = -0x7fffffff;
    for (final option in available.entries) {
      final repeated = _repeat(
        rival,
        incoming: true,
        matches: (e) =>
            e.hit &&
            e.defense == option.key &&
            e.attack == attack &&
            e.element == element,
      );
      final held = _repeat(
        rival,
        incoming: true,
        matches: (e) =>
            e.avoided &&
            e.defense == option.key &&
            e.attack == attack &&
            e.element == element,
      );
      final candidate =
          option.value +
          _weight(
            repeated
                ? -4
                : held
                ? 2
                : 0,
          );
      if (candidate > score) {
        score = candidate;
        best = option.key;
      }
    }
    return best;
  }
}

class _Exchange {
  const _Exchange(
    this.incoming,
    this.avoided,
    this.recovered,
    this.hit,
    this.defense,
    this.attack,
    this.element,
  );
  final bool incoming, avoided, recovered, hit;
  final String defense, attack, element;
}
