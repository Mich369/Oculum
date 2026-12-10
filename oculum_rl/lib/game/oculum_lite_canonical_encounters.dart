part of 'oculum_lite_run.dart';

enum _DrownedPoolRole { assalto, difesa, distanza, fianco }

class _DrownedPoolMember {
  const _DrownedPoolMember(this.id, this.role, this.element, this.threat);

  final String id, element;
  final _DrownedPoolRole role;
  final int threat;
}

// All entries already have a matching identity and atlas in the RL renderer.
// Catalogue candidates with no usable atlas are not eligible for generation.
const _drownedPool = [
  _DrownedPoolMember('base_affogato_04', _DrownedPoolRole.distanza, 'acqua', 1),
  _DrownedPoolMember(
    'habitat_affogato_granchio_delle_anfore',
    _DrownedPoolRole.difesa,
    'acqua',
    2,
  ),
  _DrownedPoolMember(
    'eiva_razza_cisterne_variante_natura',
    _DrownedPoolRole.fianco,
    'natura',
    2,
  ),
  _DrownedPoolMember(
    'affogato_razziatore_delle_fronde',
    _DrownedPoolRole.assalto,
    'acqua',
    2,
  ),
];

const _frondRaiderId = 'affogato_razziatore_delle_fronde';
const _urnCrabId = 'habitat_affogato_granchio_delle_anfore';

// Spynalash and Frondaglide are source techniques. The other actions are
// explicitly RL adaptations of the same anatomy, amphora and terrain tactics.
const _frondRaiderSkills = <_SecretRosterMove>[
  _SecretRosterMove(
    'frd-spynalash',
    'Spynalash',
    'cone',
    _SecretRosterAction.impact,
    2.5,
    2.9,
    .54,
    .54,
    .84,
    16,
    singleTarget: true,
    sourceId: 'affogato_razziatore_delle_fronde_skill_spynalash',
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-glide',
    'Frondaglide',
    'line',
    _SecretRosterAction.sidestep,
    6,
    2.2,
    .29,
    .39,
    .59,
    0,
    sourceId: 'affogato_razziatore_delle_fronde_skill_frondaglide',
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-fan',
    'Ventaglio di fronde',
    'cone',
    _SecretRosterAction.impact,
    3.8,
    4.3,
    .54,
    .72,
    1.17,
    17,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-thorn',
    'Spina d’anfora',
    'line',
    _SecretRosterAction.spike,
    6,
    6.5,
    .26,
    .56,
    .90,
    13,
    singleTarget: true,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-leap',
    'Fronde affioranti',
    'circle',
    _SecretRosterAction.impact,
    4.1,
    1.55,
    0,
    .62,
    1.16,
    15,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-hook',
    'Uncino di steli',
    'line',
    _SecretRosterAction.grapple,
    4.3,
    4.55,
    .55,
    .62,
    1.12,
    13,
    singleTarget: true,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-repel',
    'Urto d’anfora',
    'cone',
    _SecretRosterAction.repel,
    2.7,
    3.1,
    .59,
    .59,
    1.10,
    12,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-screen',
    'Riparo di fronde',
    'circle',
    _SecretRosterAction.cover,
    5,
    1.05,
    0,
    .61,
    1.30,
    0,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-ward',
    'Intreccio d’anfora',
    'circle',
    _SecretRosterAction.ward,
    4.5,
    1.16,
    0,
    .58,
    1.04,
    0,
    guard: .11,
    element: 'acqua',
  ),
];

const _frondRaiderOpens = <_SecretRosterMove>[
  _SecretRosterMove(
    'frd-open-tide',
    'Open · Corona di spine',
    'circle',
    _SecretRosterAction.repel,
    5,
    2.1,
    0,
    .89,
    1.36,
    20,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'frd-open-reef',
    'Open · Frangente delle fronde',
    'cone',
    _SecretRosterAction.impact,
    5.1,
    5.55,
    .49,
    .85,
    1.36,
    22,
    element: 'acqua',
  ),
];

// The crab defends a site with its shell and broad claws instead of planting
// cover or behaving as a ranged raider. Numbers and extra moves are RL design.
const _urnCrabSkills = <_SecretRosterMove>[
  _SecretRosterMove(
    'urn-ram',
    'Urto del carapace',
    'line',
    _SecretRosterAction.pounce,
    3.7,
    3.7,
    .59,
    .60,
    1.1,
    16,
    singleTarget: true,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-plates',
    'Piastre sovrapposte',
    'circle',
    _SecretRosterAction.ward,
    5.6,
    1.10,
    0,
    .68,
    1.21,
    0,
    guard: .16,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-sweep',
    'Falciata di chele',
    'cone',
    _SecretRosterAction.impact,
    3,
    3.35,
    .44,
    .68,
    1.09,
    17,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-hook',
    'Morsa dell’anfora',
    'line',
    _SecretRosterAction.grapple,
    2.6,
    2.95,
    .58,
    .56,
    1.04,
    14,
    singleTarget: true,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-fan',
    'Spazzata di fondale',
    'cone',
    _SecretRosterAction.repel,
    2.85,
    3.15,
    .49,
    .62,
    1.10,
    13,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-crush',
    'Schianto delle piastre',
    'circle',
    _SecretRosterAction.impact,
    3.2,
    1.45,
    0,
    .75,
    1.18,
    18,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-side',
    'Passo di fianco',
    'line',
    _SecretRosterAction.sidestep,
    4.5,
    1.85,
    .32,
    .44,
    .71,
    0,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-point',
    'Punta della chela',
    'line',
    _SecretRosterAction.impact,
    2.1,
    2.4,
    .39,
    .44,
    .79,
    13,
    singleTarget: true,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-shell',
    'Chiusura del carapace',
    'circle',
    _SecretRosterAction.ward,
    3.4,
    1.22,
    0,
    .53,
    1.12,
    0,
    guard: .12,
    element: 'acqua',
  ),
];

const _urnCrabOpens = <_SecretRosterMove>[
  _SecretRosterMove(
    'urn-open-ring',
    'Open · Cerchio dei frantumi',
    'circle',
    _SecretRosterAction.repel,
    3.5,
    2.15,
    0,
    .90,
    1.44,
    21,
    element: 'acqua',
  ),
  _SecretRosterMove(
    'urn-open-break',
    'Open · Morsa di risacca',
    'cone',
    _SecretRosterAction.grapple,
    3.7,
    4.0,
    .50,
    .86,
    1.41,
    20,
    element: 'acqua',
  ),
];

typedef _CanonicalKit = ({
  List<_SecretRosterMove> skills,
  _SecretRosterMove open,
  double attackReach,
});

extension LiteCanonicalEncounters on LiteRun {
  List<String> _drownedWingComposition(int count, _LiteRandom rng) {
    final eligible = _drownedPool
        .where(
          (member) =>
              difficulty.index >= LiteDifficulty.medio.index ||
              member.role != _DrownedPoolRole.assalto,
        )
        .toList();
    final remaining = [...eligible];
    final group = <_DrownedPoolMember>[];
    for (var i = 0; i < count; i++) {
      if (remaining.isEmpty) remaining.addAll(eligible);
      final roles = group.map((member) => member.role).toSet();
      final elements = group.map((member) => member.element).toSet();
      final guardPresent = group.any(
        (member) => member.role == _DrownedPoolRole.difesa,
      );
      final candidates = i == count - 1 && count >= 3 && !guardPresent
          ? remaining
                .where((member) => member.role == _DrownedPoolRole.difesa)
                .toList()
          : remaining;
      int weight(_DrownedPoolMember member) =>
          (roles.contains(member.role) ? 2 : 4) +
          (elements.contains(member.element) ? 0 : 1) +
          (difficulty.index >= LiteDifficulty.difficile.index
              ? member.threat - 1
              : 2 - member.threat);
      final pickFrom = candidates.isEmpty ? remaining : candidates;
      var choice = rng.nextInt(
        pickFrom.fold(0, (sum, member) => sum + weight(member)),
      );
      final member = pickFrom.firstWhere((member) {
        choice -= weight(member);
        return choice < 0;
      });
      group.add(member);
      remaining.remove(member);
    }
    return [for (final member in group) member.id];
  }

  /// Independent of the run RNG, spawn ordinal and the host's frame timing.
  /// Same seed + difficulty = same species kit everywhere in this run.
  _CanonicalKit? _canonicalKit(String? species) {
    if (!canonicalEncounters || species == null) return null;
    final (skills, opens, salt) = switch (species) {
      _frondRaiderId => (_frondRaiderSkills, _frondRaiderOpens, 0x41f797),
      _urnCrabId => (_urnCrabSkills, _urnCrabOpens, 0x59279b),
      _ => (const <_SecretRosterMove>[], const <_SecretRosterMove>[], 0),
    };
    if (skills.isEmpty) return null;
    return _canonicalKits.putIfAbsent(species, () {
      final rng = _LiteRandom(seed ^ salt ^ (difficulty.index * 7907))
        ..nextDouble()
        ..nextDouble();
      final pool = [...skills];
      bool attacking(_SecretRosterMove move) => move.damage > 0;
      final groupMoves = pool
          .where((move) => attacking(move) && !move.singleTarget)
          .toList();
      final wide = groupMoves[rng.nextInt(groupMoves.length)];
      pool.remove(wide);
      final attacks = pool.where(attacking).toList();
      final attack = attacks[rng.nextInt(attacks.length)];
      pool.remove(attack);
      final utility = pool.where((move) => !attacking(move)).toList();
      return (
        skills: List.unmodifiable([
          wide,
          attack,
          utility[rng.nextInt(utility.length)],
        ]),
        open: opens[rng.nextInt(opens.length)],
        attackReach: max(wide.startRange, attack.startRange),
      );
    });
  }

  List<String> canonicalSkillCandidates(LiteEnemy enemy) {
    if (!canonicalEncounters) return const [];
    final skills = switch (_nativeSecretEnemyId(enemy)) {
      _frondRaiderId => _frondRaiderSkills,
      _urnCrabId => _urnCrabSkills,
      _ => const <_SecretRosterMove>[],
    };
    return List.unmodifiable(skills.map((move) => move.id));
  }

  String? canonicalOpenFor(LiteEnemy enemy) =>
      _canonicalKit(_nativeSecretEnemyId(enemy))?.open.id;

  bool _canRestoreRosterMove(String species, String move) {
    final profile = _secretRosterProfiles[species];
    return profile != null && _secretTechnique(species, profile, move) != null;
  }
}
