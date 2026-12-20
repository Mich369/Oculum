import '../game/oculum_opposed_attack.dart';

// Immutable presentation data. Never retain a mutable sheet or a network map.
enum Strike {
  blade('Fendente'),
  force('Schianto'),
  bolt('Proiettile'),
  beam('Raggio'),
  magic('Magia'),
  area('Area'),
  volley('Raffica'),
  open('Skill Open'),
  eye('Occhio dei Caduti'),
  clone('Clone'),
  summon('Evocazione'),
  rebirth('Rinascita'),
  heal('Cura'),
  boon('Potenziamento'),
  curse('Malus'),
  shift('Trasformazione'),
  counter('Contrattacco');

  const Strike(this.title);
  final String title;
  bool get dramatic =>
      const {open, eye, clone, summon, rebirth, shift}.contains(this);
}

enum Contact {
  pending('Difesa in attesa'),
  miss('Mancato'),
  dodge('Schivata'),
  parry('Parata'),
  resist('Resistenza'),
  counter('Contrattacco'),
  immune('Immune'),
  stopped('Annullato'),
  absorbed('Assorbito'),
  reduced('Ridotto'),
  hit('A segno'),
  effect('Attivazione');

  const Contact(this.title);
  final String title;
}

typedef Ward = ({bool purple, bool broken, int amount});
int _amount(Object? value) =>
    value is num && value.isFinite ? value.toInt().clamp(0, 100000000) : 0;

class FightBeat {
  const FightBeat({
    required this.id,
    required this.from,
    required this.to,
    required this.kind,
    required this.contact,
    this.groupId = '',
    this.skill = '',
    this.element = '',
    this.hp = 0,
    this.temp = 0,
    this.healed = 0,
    this.attack,
    this.defense,
    this.wards = const [],
    this.critical = false,
    this.downedByHit = false,
    this.strikes = 1,
    this.natural,
    this.defenseRoll,
  });
  final String id, from, to, skill, element;

  /// Optional authoritative action ID. Never derive it from a title, target
  /// count or timing. Unrelated attacks can have the same caster and roll.
  final String groupId;
  bool sharesCast(FightBeat other) =>
      groupId.isNotEmpty && from == other.from && groupId == other.groupId;
  final Strike kind;
  final Contact contact;
  final int hp, temp, healed, strikes;
  final int? attack, defense, natural, defenseRoll;
  final List<Ward> wards;
  final bool critical, downedByHit;
  bool get pending => contact == Contact.pending;
  int get lead => kind.dramatic ? 1120 : 0;
  int get impact => lead + 800;
  int get length => pending ? lead + 300 : impact + wards.length * 440 + 850;
  String get title => skill.isEmpty ? kind.title : skill;
  String get result => [
    if (critical) 'Critico',
    if (wards.isEmpty || contact == Contact.reduced)
      contact == Contact.effect ? kind.title : contact.title,
    for (final w in wards)
      '${w.purple ? "Scudo Oculum" : "Scudo"} −${w.amount}${w.broken ? " · rotto" : ""}',
    if (temp > 0) '−$temp PV temp.',
    if (hp > 0) '−$hp PV' else if (wards.isNotEmpty) 'PV intatti',
    if (healed > 0) '+$healed PV',
  ].join('   ·   ');

  static bool _counterReturn(Map m) {
    final origin = m['counterAttackDamageOf'];
    if (origin is! String || origin.isEmpty || m['status'] != 'resolved') {
      return false;
    }
    return switch (m['defenseChoice']) {
      'controattacco_ricevuto' => m['id'] == 'counter:$origin',
      'rimando_controattacco' =>
        m['id'] == 'counter-reflect:$origin' &&
            m['counterReflectionOf'] == origin &&
            m['choice'] == 'counter_reflection',
      _ => false,
    };
  }

  static bool _confirmedCounter(Map m, int attack, int defense) {
    final reply = m['counterAttackResponse'];
    return reply is Map &&
        reply['id'] == 'counter:${m['id']}' &&
        reply['sourceTag'] == m['targetTag'] &&
        reply['targetTag'] == m['sourceTag'] &&
        m['scope'] != null &&
        m['encounterId'] != null &&
        reply['scope'] == m['scope'] &&
        reply['encounterId'] == m['encounterId'] &&
        reply['attack'] == defense &&
        oculumCounterAttackPercentages(attack, defense).incomingPercent == 0;
  }

  static Strike classify(Map m) {
    if (_counterReturn(m)) return Strike.counter;
    final choice = m['choice'];
    final name = '${m['abilityName'] ?? ''}'.toLowerCase();
    final meccanio = m['meccanioAttack'];
    final mode = meccanio is Map ? meccanio['kind'] : meccanio;
    if (m['isOpen'] != false &&
        (m['isOpen'] == true ||
            _amount(m['statOpenGroupHits']) > 0 ||
            mode == 'missile' ||
            mode == 'automatic' ||
            m['abilityType'] == 'open' ||
            choice == 'open')) {
      return Strike.open;
    }
    if (m['isCounter'] == true || m['counterAttack'] == true) {
      return Strike.counter;
    }
    final radius = m['areaRadius'];
    if (m['areaAttack'] != false &&
        (m['areaAttack'] == true ||
            m['referenceMadnessWave'] == true ||
            radius is num && radius.isFinite && radius > 0)) {
      return Strike.area;
    }
    // The aiming stat and equipped weapon do not define every technique.
    // E.g. Scostu still carries a firearm when he punches.
    if (m['scostuPunch'] == true || m['stat20WillSlam'] == true) {
      return Strike.force;
    }
    if (m['senkaMoonCut'] == true ||
        m['boneVolley'] == true ||
        mode == 'claw') {
      return Strike.blade;
    }
    if (m['gunFollowup'] == true ||
        m['lunarGuardianStone'] == true ||
        m['lunarGuardianEruption'] == true ||
        m['cycleSpines'] == true ||
        m['aculotideSpine'] == true ||
        m['frutibushLeaf'] == true) {
      return Strike.bolt;
    }
    if (mode == 'lightning' || mode == 'sphere') return Strike.magic;
    if (_amount(m['hitCount']) > 1 || _amount(m['landedStrikes']) > 1) {
      return Strike.volley;
    }
    if (mode == 'plasma_ray' ||
        mode == 'rays' ||
        name.contains('raggio') ||
        name.contains('laser')) {
      return Strike.beam;
    }
    if (m['sourceFirearm'] == true ||
        choice == 'precisione' ||
        choice == 'precisione_punto_debole' ||
        name.contains('dardo') ||
        name.contains('freccia')) {
      return Strike.bolt;
    }
    if (m['magicalAttack'] == true ||
        choice == 'canalizzazione' ||
        choice == 'volonta') {
      return Strike.magic;
    }
    if (choice == 'schianto' || choice == 'forza') return Strike.force;
    return Strike.blade;
  }

  static FightBeat? read(Map m) {
    if (m['historicalFx'] == true ||
        m['suppressFx'] == true ||
        m['closedForFightRestart'] == true ||
        m['opposedRollDraft'] == true ||
        (m['counterReflectionOf'] != null &&
            m['counterReflectionSkipped'] != null) ||
        m['attack'] is! int ||
        !const {'pending', 'resolved'}.contains(m['status'])) {
      return null;
    }
    final id = '${m['id'] ?? ''}',
        from = '${m['sourceTag'] ?? ''}',
        to = '${m['targetTag'] ?? ''}';
    if (id.isEmpty || from.isEmpty || to.isEmpty) return null;
    final secondary = m['kind'] == 'guardian_secondary';
    final raw = secondary ? m['guardianSecondaryReceipt'] : m['damageReceipt'];
    final receipt = raw is Map ? raw : const {};
    final d = m['damageDisplayImpact'];
    final display = d is Map ? d : const {};
    final pending = m['status'] == 'pending';
    if (!pending && raw is! Map && (secondary || m['outcome'] != 'avoided')) {
      return null;
    }
    int loss(String key) => pending ? 0 : _amount(display[key] ?? receipt[key]);
    final hp = loss('hpLost'), temp = loss('temporaryHpLost');
    final layers = <Ward>[];
    for (final purple in [true, false]) {
      final k = purple ? 'oculumShield' : 'shield';
      final amount = loss('${k}Lost');
      if (amount > 0) {
        layers.add((
          purple: purple,
          amount: amount,
          broken: display['${k}Broken'] == true,
        ));
      }
    }
    // Guardian secondary attacks use a separate Reflexes roll. The standard
    // defense may contain the internal sentinel for accepting damage.
    final total = m[secondary ? 'secondaryDefenseTotal' : 'defense'];
    final die = m[secondary ? 'secondaryDefenseNatural' : 'defenseNatural'];
    final defense = total is int ? total : null;
    final roll = die is int && die >= 1 && die <= 20 ? die : null;
    final attack = m['attack'] as int;
    final avoided = secondary
        ? receipt['avoided'] == true &&
              (m['outcome'] == null || m['outcome'] == 'avoided')
        : m['outcome'] == 'avoided';
    Contact avoidance() {
      // A high roll can coexist with a cancelled attack. An unavailable
      // target or an automatic avoidance must never move the token.
      final review = m['opposedRollDefenseReply'];
      if (m['goblinGuardianIntercepted'] != null ||
          m['resisted'] == true ||
          m['referenceAnatomicalTargetUnavailable'] == true ||
          m['lunarGuardianCoreUnavailable'] == true ||
          m['senkaImpaleUnavailable'] == true ||
          m['senkaShadowAvoided'] == true ||
          m['maskedShadowAvoided'] == true ||
          m['cynervailBodyPhased'] == true ||
          (review is Map && review['comparison'] != 'roll') ||
          defense == null ||
          roll == null) {
        return Contact.miss;
      }
      if (secondary) return defense >= attack ? Contact.dodge : Contact.miss;
      if (m['defenseChoice'] == 'controattacco') {
        return _confirmedCounter(m, attack, defense)
            ? Contact.counter
            : Contact.miss;
      }
      if (oculumAttackOutcome(
            attack,
            defense,
            difficulty: '${m['difficulty'] ?? "normale"}',
          ) !=
          OculumAttackOutcome.avoided) {
        return Contact.miss;
      }
      return switch (m['defenseChoice']) {
        'riflessi' => Contact.dodge,
        'cm' => Contact.parry,
        'resistenza' => Contact.resist,
        _ => Contact.miss,
      };
    }

    final healed = pending ? 0 : _amount(display['hpGained']);
    final restored = healed > 0 && hp + temp == 0 && layers.isEmpty;
    final contact = pending
        ? Contact.pending
        : restored
        ? Contact.effect
        : hp + temp > 0
        ? (m['outcome'] == 'reduced' ? Contact.reduced : Contact.hit)
        : layers.isNotEmpty
        ? Contact.absorbed
        : m['immune'] == true
        ? Contact.immune
        : m['isCounter'] == true
        ? Contact.counter
        : avoided
        ? avoidance()
        : Contact.stopped;
    final group = m['attackGroupId'];
    return FightBeat(
      id: id,
      groupId: group is String && group.length <= 512 ? group.trim() : '',
      from: from,
      to: to,
      kind: restored ? Strike.heal : classify(m),
      healed: healed,
      downedByHit:
          !pending &&
          !secondary &&
          (contact == Contact.hit || contact == Contact.reduced) &&
          !avoided &&
          m['immune'] != true &&
          m['friendlyFireDowned'] != true &&
          receipt['targetDownedByHit'] == true &&
          _amount(receipt['hpLost']) > 0 &&
          hp > 0 &&
          healed == 0,
      contact: contact,
      hp: hp,
      temp: temp,
      wards: List.unmodifiable(layers),
      attack: attack,
      defense: pending ? null : defense,
      // Guardian and weapon follow-ups use a fixed 10, not an attack die.
      natural: !secondary && m['gunFollowup'] != true && m['natural'] is int
          ? m['natural']
          : null,
      defenseRoll: pending ? null : roll,
      critical: m['critical'] == true || m['doubleCritical'] == true,
      strikes: _amount(receipt['landedStrikes'] ?? m['hitCount']).clamp(1, 8),
      skill: '${m['abilityName'] ?? ''}'.trim(),
      element: '${m['element'] ?? ''}',
    );
  }
}

// Replayed or reordered broadcasts must never rewind a resolved packet.
class FightLedger {
  final _seen = <String, int>{};
  bool _ready = false;
  List<FightBeat> diff(Iterable<FightBeat> current) {
    final fresh = <FightBeat>[];
    final alive = <String>{};
    for (final beat in current) {
      alive.add(beat.id);
      final phase = beat.pending ? 1 : 2;
      if ((_seen[beat.id] ?? 0) >= phase) continue;
      _seen[beat.id] = phase;
      if (_ready) fresh.add(beat);
    }
    _ready = true;
    if (_seen.length > 512) {
      for (final key
          in _seen.keys
              .where((id) => !alive.contains(id))
              .take(_seen.length - 512)
              .toList()) {
        _seen.remove(key);
      }
    }
    return fresh;
  }
}
