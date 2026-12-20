part of '../../main.dart';

// ignore_for_file: invalid_use_of_protected_member

/// A grimoire is its own Art. Legacy bestiary books and homemade Arts
/// named "Grimorio" never become one merely because of their name.
CharacterArt oculumRiteGrimoire({bool tricked = false}) => CharacterArt(
  nome: tricked ? 'Grimorio truccato' : 'Grimorio',
  tipo: 'Grimorio',
  descrizione: tricked
      ? 'Tre Skill delle tue Art e tre forme viste in mano agli avversari.'
      : 'Sei pagine per le Skill delle tue Art.',
  skills: [],
  hasIntegrity: false,
  riteGrimoire: OculumRiteGrimoire._(tricked),
);

String _grimoireSkillKey(String name) =>
    _inkDigest([oculumNormalizeText(name.trim())]);
String _riteOwnKey(CharacterArt art) =>
    _inkDigest([art.nome.trim(), art.tipo.trim()]);

/// A personal page points back to the existing skill, never a second skill
/// with its own buffs, cost limits, mastery or cooldown. An observed page
/// remembers just one public catalogue form and the reader's own recovery.
final class _RitePage {
  _RitePage.own(CharacterArt art, ArtSkill skill)
    : own = _riteOwnKey(art),
      key = _grimoireSkillKey(skill.nome),
      copy = null;
  _RitePage.observed(_RiteCopy technique)
    : own = '',
      key = _grimoireSkillKey(technique.name),
      copy = technique;
  _RitePage._(this.own, this.key) : copy = null;
  final String own, key;
  final _RiteCopy? copy;

  Map<String, dynamic> toJson() => switch (copy) {
    final skill? => {
      'technique': skill.label,
      if (skill.catalogue.isNotEmpty) 'catalogue': skill.catalogue,
      'cooldown': skill.cooldown.toJson(),
    },
    null => {'art': own, 'skill': key},
  };

  static _RitePage? read(Map raw, bool observed) {
    if (!observed) {
      final art = raw['art'], skill = raw['skill'];
      final digest = RegExp(r'^[a-zA-Z0-9_-]{43}=$');
      if (art is! String ||
          skill is! String ||
          !digest.hasMatch(art) ||
          !digest.hasMatch(skill)) {
        return null;
      }
      return _RitePage._(art, skill);
    }
    final label = raw['technique'], origin = raw['catalogue'] ?? '';
    if (label is! String || origin is! String) return null;
    final found = _riteCatalogueForm(label, origin);
    if (found == null) return null;
    final cd = raw['cooldown'];
    if (cd is Map) {
      final current = found.cooldown;
      current.remaining = readIntValue(
        cd['remaining'],
      ).clamp(0, current.amount);
      if (cd['encounterKey'] is String) {
        current.encounterKey = cd['encounterKey'] as String;
      }
      if (!current.startsReady && cd['outsideReadyAt'] is String) {
        current.outsideReadyAt = DateTime.tryParse(
          cd['outsideReadyAt'] as String,
        );
      }
    }
    return _RitePage.observed(found);
  }
}

final class OculumRiteGrimoire {
  OculumRiteGrimoire._(this.tricked);
  final bool tricked;
  int get ownCapacity => tricked ? 3 : 6;
  int get filled => _pages.whereType<_RitePage>().length;
  final _pages = List<_RitePage?>.filled(6, null);

  Map<String, dynamic> toJson() => {
    'type': tricked ? 'tricked' : 'normal',
    'pages': [for (final p in _pages) p?.toJson()],
  };
  static OculumRiteGrimoire? fromJson(Object? raw) {
    if (raw is! Map || !const {'normal', 'tricked'}.contains(raw['type'])) {
      return null;
    }
    final book = OculumRiteGrimoire._(raw['type'] == 'tricked');
    final pages = raw['pages'];
    if (pages is List) {
      for (final (i, data) in pages.take(6).indexed) {
        if (data is! Map) continue;
        final page = _RitePage.read(data, i >= book.ownCapacity);
        if (page != null && book._accepts(i, page)) book._pages[i] = page;
      }
    }
    return book;
  }

  bool _accepts(int index, _RitePage? page) =>
      index >= 0 &&
      index < 6 &&
      (_pages[index]?.copy?.cooldown.ready ?? true) &&
      (page == null ||
          (page.copy == null) == (index < ownCapacity) &&
              !_pages.any((p) => p?.key == page.key));
}

final class _RiteCopy {
  _RiteCopy({
    required this.label,
    required this.catalogue,
    required this.name,
    required this.level,
    required this.text,
    required this.cost,
    required this.cooldown,
    required this.effects,
    required this.requirements,
    required this.requiredLevel,
    required this.natural,
  });
  final String label, catalogue, name, text;
  final int level, requiredLevel;
  final bool natural;
  final Map<String, dynamic> requirements;
  final OculumSkillCost cost;
  final OculumAbilityCooldown cooldown;
  final List<OculumStructuredEffect> effects;
  bool get supported =>
      effects.isNotEmpty &&
      cost.isValid() &&
      !cost.perTurn &&
      !cost.additionalCosts.any((c) => c.perTurn) &&
      effects.every(_riteSupportedTarget);

  String get title =>
      '$name · ${const ['I', 'II', 'III', 'IV', 'V'][level - 1]}';
  String get price => [
    for (final c in [cost, ...cost.additionalCosts])
      if (c.resource != 'nessuna')
        '${c.variable ? '${c.minimum}–${c.maximum}' : c.amountExpression} ${oculumArtSkillCostResourceLabel(c.resource)}',
    if (cooldown.amount > 0) 'CD ${cooldown.amount} ${cooldown.unit}',
  ].join(' · ');
}

// Restrict copies to whole hostile forms the normal planner can resolve.
// Do not extract just the advantageous part of a mixed form, a summon,
// a passive, a sacrifice, a transformation or an actor-specific action.
bool _riteSupportedTarget(OculumStructuredEffect e) =>
    !e.killSource &&
    !e.scaleMonsterWeakOpen &&
    !oculumFormulaUsesTotalPower(e.valueExpression) &&
    !oculumIsWeldSpiderBeamEffect(e.id) &&
    !oculumIsSonoreyeBellEffect(e.id) &&
    !e.resource.startsWith('corruption') &&
    !e.id.contains('cycle_lunar_bite_') &&
    !e.id.startsWith('rock_slime_') &&
    const {
      'danno',
      'danno_percentuale',
      'stato',
      'modifica_statistica',
      'modifica_sottotratto',
      'difesa',
      'rimuovi_vita',
    }.contains(e.type) &&
    (const {'nemico', 'bersaglio'}.contains(e.recipient) ||
        e.recipient == 'se_stesso' &&
            e.mode == 'prossima_azione' &&
            e.type == 'danno');

/// Resolve the exact, publicly named form. No remote formulas, player
/// sheets, hidden roster entries or attacker stats are consulted here.
_RiteCopy? _riteCatalogueForm(String label, String catalogue) {
  if (label.length > 220 || catalogue.length > 140 || label.contains(' + ')) {
    return null;
  }
  final split = label.split(' / ');
  if (split.length != 2 || split.any((s) => s.trim().isEmpty)) return null;
  const levels = ['I', 'II', 'III', 'IV', 'V'];
  final candidates = <_RiteCopy>[];

  void readArt(CharacterArt art) {
    if (art.nome != split[0] || art.riteGrimoire != null) return;
    for (final skill in art.skills) {
      for (final (i, roman) in levels.indexed) {
        final level = i + 1;
        if ('${skill.nome} $roman' != split[1] ||
            skill.tipoPerLivello(level).toLowerCase().contains('passiv')) {
          continue;
        }
        final min = skill.oculumMinimoPerLivello(level);
        final max = skill.oculumMassimoPerLivello(level);
        final description = skill.testoEvoluzione(level);
        final requiredLevel = RegExp(
          r'Richiede livello\s+(\d+)',
          caseSensitive: false,
        ).firstMatch(description);
        final cost = OculumSkillCost(
          resource: switch (oculumRecognizedArtKind(art)) {
            'emblem' => 'nessuna',
            'illness' => 'follia',
            _ => skill.risorsaCostoPerLivello(level),
          },
          amountExpression: '$min',
          variable: min != max,
          minimum: min,
          maximum: max,
          additionalCosts: skill.additionalCostsPerLevel[i],
        );
        candidates.add(
          _RiteCopy(
            label: label,
            catalogue: catalogue,
            name: skill.nome,
            level: level,
            text: description,
            requirements: skill.unlockRequirementsPerLevel[i],
            requiredLevel: int.tryParse(requiredLevel?.group(1) ?? '') ?? 0,
            natural: false,
            cost: cost,
            cooldown: skill.cooldownPerLivello[i],
            effects: skill
                .effettiEvoluzione(level)
                .where((e) => e.enabled)
                .toList(),
          ),
        );
      }
    }
  }

  if (catalogue.isNotEmpty) {
    final monster = monsterBookEntryById(catalogue);
    if (monster == null) return null;
    final primary = oculumMonsterBookArt(monster);
    readArt(primary);
    for (final art in oculumMonsterBookAdditionalArts(monster)) {
      readArt(art);
    }
    for (final skill in _monsterBookSkills(monster, catalogueArt: primary)) {
      if (skill.nome != split[0] || skill.passiva) continue;
      for (final (i, form) in skill.forme.indexed) {
        if (i >= levels.length ||
            form.nome != split[1] ||
            form.azioneGratuita ||
            form.tipo.toLowerCase().contains('passiv')) {
          continue;
        }
        final cost = oculumCharacterSkillFormCost(form);
        if (cost == null) continue;
        candidates.add(
          _RiteCopy(
            label: label,
            catalogue: catalogue,
            name: skill.nome,
            level: i + 1,
            text: form.descrizione,
            requiredLevel: readIntValue(form.livello),
            requirements: form.unlockRequirements,
            natural: true,
            cost: cost,
            cooldown: form.cooldownStrutturato ?? OculumAbilityCooldown(),
            effects: form.effettiStrutturati.where((e) => e.enabled).toList(),
          ),
        );
      }
    }
  } else {
    final rite = oculumRiteArtByName(split[0]);
    if (rite != null) {
      readArt(rite);
    } else {
      for (final art in oculumStarterArtChoices()) {
        readArt(art);
      }
    }
  }
  final choice = candidates.singleOrNull;
  return choice?.supported == true ? choice : null;
}

// The receipt follows the validated in-memory request, not the public wire
// format or the saved character. Revealing a token later never reveals attacks
// it made while hidden. A new fight, room or campaign cannot reuse a receipt.
final _riteAssessed = Expando<bool>();
final _riteSeen = Expando<_RiteSight>();

final class _RiteSight {
  _RiteSight(
    this.scope,
    this.observers,
    this.label,
    this.catalogue,
    this.signs,
  );
  final _EivaAnchor scope;
  final String label, catalogue;
  final Set<(String, String)> observers;
  final Set<String> signs;
  late final _RiteCopy? form = _lookup();

  _RiteCopy? _lookup() {
    final skill = _riteCatalogueForm(label, catalogue);
    if (skill == null) return null;
    // The packet proves which form was visible, never its costs or formulas.
    // Unknown or partial effects cannot authorize a different catalogue form.
    if (!skill.effects.every((e) => signs.contains('${e.id}|${e.type}'))) {
      return null;
    }
    return skill;
  }
}

bool _riteVisible(Map token) =>
    token['hidden'] != true &&
    token['visible'] != false &&
    token['outsideFight'] != true &&
    token['forgottenByBalena'] != true &&
    !const {'dead', 'fled', 'expired', 'hidden'}.contains(token['status']);

typedef _RiteCandidate = ({_RitePage page, String title, String subtitle});
typedef _RiteOwn = ({CharacterArt art, ArtSkill skill});
typedef _RiteAttack = ({
  String name,
  String summary,
  String element,
  List<Map<String, dynamic>> effects,
  bool Function() available,
  bool Function() commit,
});

extension _OculumRiteGrimoire on _OculumHomePageState {
  // A shared token can contain a book ID even before its name has been
  // revealed. The Master's private roster and local nicknames never grant
  // that discovery. An empty ID denotes a visible character, not a monster.
  String? _ritePublicCatalogue(Map<String, dynamic> token) {
    final local = referenceUsesLocalTurnState;
    final public = local ? oculumPublicEncounterIdentity(token) : token;
    final name = '${public['name'] ?? ''}'.trim();
    if (!_riteVisible(token) ||
        name.isEmpty ||
        name == '???' ||
        name == oculumForgottenCharacterName ||
        campaignHasForgottenCharacter(onlineCombatTokenTag(token))) {
      return null;
    }
    final id =
        token['monsterBookId'] ??
        (local ? token['monsterBookSourceId'] : null) ??
        '';
    if (id is! String || id.length > 140) return null;
    if (id.isEmpty) return '';
    if (!monsterBookPartyKnowsName(id) ||
        monsterBookEntryById(id)?.visibleInMonsterBook != true) {
      return null;
    }
    return id;
  }

  // Called once a declaration has passed sender, instance and target checks.
  void _rememberRiteSkill(Map<String, dynamic> request) {
    final label = request['abilityName'];
    if (label is! String ||
        label.length > 220 ||
        !label.contains(' / ') ||
        label.contains(' + ') ||
        _riteAssessed[request] == true) {
      return;
    }
    // A replay of this same packet must not become visible retroactively.
    _riteAssessed[request] = true;
    if (request['opposedRollDraft'] == true ||
        request['sourceInvisibility'] == true ||
        request['sourceTransparency'] == true ||
        request['status'] == 'cancelled' ||
        request['hidden'] == true ||
        request['visible'] == false ||
        request['encounterId'] != onlineCombatEncounterId) {
      return;
    }
    final roster = onlineCombatTokens().where(_riteVisible).toList();
    final source = roster
        .where((t) => onlineCombatTokenTag(t) == request['sourceTag'])
        .singleOrNull;
    final target = roster
        .where((t) => onlineCombatTokenTag(t) == request['targetTag'])
        .singleOrNull;
    if (source == null ||
        target == null ||
        combatParticipantsShareTeam(source, target)) {
      return;
    }
    final signs = <String>{};
    final raw = request['effects'];
    if (raw is List) {
      for (final effect in raw.take(40).whereType<Map>()) {
        final id = effect['id'], type = effect['type'];
        if (id is String &&
            type is String &&
            id.length <= 150 &&
            type.length <= 50) {
          signs.add('$id|$type');
        }
      }
    }
    final prepared = request['riteAttackEffect'];
    if (prepared is String && prepared.length <= 150) {
      signs.add('$prepared|danno');
    }
    if (signs.isEmpty) return;
    final monster = _ritePublicCatalogue(source);
    if (monster == null) return;
    final observers = <(String, String)>{
      for (final token in roster)
        if (!combatParticipantsShareTeam(source, token) &&
            (identical(token, target) ||
                combatParticipantTeamId(source) != 'neutral' &&
                    combatParticipantTeamId(token) != 'neutral'))
          (onlineCombatTokenTag(token), '${token['fightInstanceId'] ?? ''}'),
    };
    final group = _eivaGroup(onlineCombatEncounterId);
    if (group == null ||
        group['fightStarted'] != true ||
        group['combatEnded'] == true) {
      return;
    }
    _riteSeen[request] = _RiteSight(
      _eivaIdentity(onlineCombatEncounterId, group, _eivaTokens(group), ''),
      observers,
      label,
      monster,
      signs,
    );
  }

  /// Pending effects can be consumed before a packet is emitted. Preserve
  /// only the exact public label. A self-bonus has no target entry, so it
  /// also needs the public effect ID. A mixed origin never publishes extra
  /// metadata, nor does a homemade Skill, nickname or hidden source.
  ({String name, String? id})? _ritePublicAttack(String sourceTag) {
    final active = activeStructuredEffects
        .where(
          (e) =>
              e['type'] == 'pending_target' &&
                  e['effect'] is Map &&
                  (e['effect'] as Map)['recipient'] != 'alleato' ||
              e['type'] == 'danno' && e['mode'] == 'prossima_azione',
        )
        .toList();
    final label = active.map((e) => e['source']).toSet().singleOrNull;
    if (label is! String || !label.contains(' / ')) return null;
    final source = onlineCombatTokens()
        .where((t) => onlineCombatTokenTag(t) == sourceTag)
        .singleOrNull;
    if (source == null ||
        !_riteVisible(source) ||
        activeConditions.any(
          (c) => const {'invisibile', 'trasparenza'}.contains(c.conditionType),
        )) {
      return null;
    }
    final id = _ritePublicCatalogue(source);
    if (id == null) return null;
    final skill = _riteCatalogueForm(label, id);
    if (skill == null) return null;
    final signs = <String>{};
    String? prepared;
    for (final e in active) {
      if (e['type'] == 'pending_target') {
        final effect = e['effect'] as Map;
        signs.add('${effect['id']}|${effect['type']}');
      } else {
        if (prepared != null || e['effectId'] is! String) return null;
        prepared = e['effectId'] as String;
        signs.add('$prepared|danno');
      }
    }
    if (!skill.effects.every((e) => signs.contains('${e.id}|${e.type}')) ||
        (prepared != null &&
            !skill.effects.any(
              (e) =>
                  e.type == 'danno' &&
                  e.id == prepared &&
                  e.mode == 'prossima_azione',
            ))) {
      return null;
    }
    return (name: skill.label, id: prepared);
  }

  Iterable<_RiteCopy> _riteRecentForms() sync* {
    final anchor = _eivaAnchor(onlineCombatEncounterId);
    if (anchor == null || !_eivaSheetEditable(anchor)) return;
    final owner = onlineCombatTokens()
        .where(
          (t) => onlineCombatTokenTag(t) == anchor.owner && _riteVisible(t),
        )
        .singleOrNull;
    if (owner == null) return;
    final group = _eivaGroup(anchor.encounter);
    if (group == null) return;
    final scope = _eivaIdentity(
      anchor.encounter,
      group,
      _eivaTokens(group),
      '',
    );
    final seen = <String>{};
    for (final request in onlineCombatRequests.values.toList().reversed) {
      final witness = _riteSeen[request];
      if (witness == null ||
          witness.scope != scope ||
          witness.catalogue.isNotEmpty &&
              !monsterBookPartyKnowsName(witness.catalogue) ||
          !witness.observers.contains((
            anchor.owner,
            '${owner['fightInstanceId'] ?? ''}',
          )) ||
          request['encounterId'] != anchor.encounter ||
          !_onlineCombatFightIsCurrent(request) ||
          !const {
            'pending',
            'resolved',
            'acknowledged',
          }.contains(request['status'])) {
        continue;
      }
      final skill = witness.form;
      if (skill == null || !seen.add(_grimoireSkillKey(skill.name))) continue;
      yield skill;
      if (seen.length >= 3) return;
    }
  }

  bool _riteCanEdit(CharacterArt book) =>
      mounted &&
      schedaCorrente >= 0 &&
      schedaCorrente < schedePersonaggio.length &&
      _stat35CanEdit &&
      arti.contains(book) &&
      book.riteGrimoire != null &&
      book.sbloccata &&
      book.inUso &&
      !readBoolValue(
        schedePersonaggio[schedaCorrente]['realtimeSharedSheet'],
      ) &&
      (!currentCombatIsActive() ||
          controlsOnlineCombatSheet(sheetTagAt(schedaCorrente)));

  bool _riteOwnForm(CharacterArt art, ArtSkill skill, int form) =>
      form >= 1 &&
      form <= artMaxLevel(art) &&
      art.sbloccata &&
      !skill.tipoPerLivello(form).toLowerCase().contains('passiv') &&
      (skill.effettiEvoluzione(form).any((e) => e.enabled) ||
          skill.testoEvoluzione(form).trim().isNotEmpty &&
              skill.testoEvoluzione(form).trim() != '???');

  Iterable<_RiteOwn> _riteOwnSkills() sync* {
    for (final art in arti) {
      final starterBook =
          art.riteGrimoire != null &&
          const {'grimoire', 'tricked'}.contains(art.riteKind);
      if ((art.riteGrimoire != null && !starterBook) ||
          oculumIsMonsterWeakOpen(art) ||
          !art.sbloccata) {
        continue;
      }
      for (final skill in art.skills) {
        if (skill.nome.trim().isEmpty || skill.nome.trim() == '???') continue;
        for (var f = 1; f <= artMaxLevel(art); f++) {
          if (!_riteOwnForm(art, skill, f)) continue;
          yield (art: art, skill: skill);
          break;
        }
      }
    }
  }

  _RiteOwn? _riteBound(_RitePage page) => _riteOwnSkills()
      .where(
        (s) =>
            _riteOwnKey(s.art) == page.own &&
            _grimoireSkillKey(s.skill.nome) == page.key,
      )
      .singleOrNull;

  Iterable<_RiteCandidate> _riteChoices(CharacterArt art, int slot) sync* {
    if (!_riteCanEdit(art)) return;
    final book = art.riteGrimoire!;
    if (slot < book.ownCapacity) {
      // Resolve ambiguous names once, without rehashing every Art for
      // every page shown by the picker.
      final matches = <(String, String), _RiteCandidate?>{};
      for (final own in _riteOwnSkills()) {
        final page = _RitePage.own(own.art, own.skill);
        if (!book._accepts(slot, page)) continue;
        final key = (page.own, page.key);
        matches[key] = matches.containsKey(key)
            ? null
            : (page: page, title: own.skill.nome, subtitle: own.art.nome);
      }
      yield* matches.values.whereType<_RiteCandidate>();
    } else {
      for (final skill in _riteRecentForms()) {
        final page = _RitePage.observed(skill);
        if (book._accepts(slot, page) && !_riteRepeatedCopy(skill)) {
          yield (page: page, title: skill.title, subtitle: skill.price);
        }
      }
    }
  }

  // A second book, or seeing an already owned Skill, cannot supply a
  // second pool of cooldowns. Check again if the reader learns it later.
  bool _riteRepeatedCopy(_RiteCopy copy) {
    final name = oculumNormalizeText(copy.name.trim());
    if (_riteOwnSkills().any(
      (own) => oculumNormalizeText(own.skill.nome.trim()) == name,
    )) {
      return true;
    }
    return arti.any(
      (a) =>
          a.riteGrimoire?._pages.any(
            (p) =>
                p?.copy != null &&
                !identical(p!.copy, copy) &&
                oculumNormalizeText(p.copy!.name.trim()) == name,
          ) ==
          true,
    );
  }

  bool _riteCopyReady(_RiteCopy copy) =>
      currentCombatIsActive() &&
      !outsideFight &&
      copy.cooldown.ready &&
      !_riteRepeatedCopy(copy) &&
      progressionRequirementsMet(copy.requirements) &&
      leggiNumero(livelloController) >= copy.requiredLevel &&
      combatTextRequirementsMet(copy.text) &&
      combatAbilityCostAvailable(copy.cost, '');

  List<Map<String, dynamic>> _riteFreeze(
    _RiteCopy copy,
    Map<String, int> paid,
  ) {
    // Match the normal target runtime. Resolve only the reader's formulas and
    // dice once, before the attack planner splits damage between recipients.
    final vars = <String, num>{
      ...formulaValueContext(),
      'hp_max': maxHp(),
      'hp_current': hpCorrenti(),
    };
    final frozen = <Map<String, dynamic>>[];
    for (final original in copy.effects) {
      final effect = OculumStructuredEffect.fromJson(original.toJson());
      final area = effect.type == 'danno' && effect.maximumTargets > 1;
      final parts = oculumSplitAreaDamageExpression(effect.valueExpression);
      if (area) effect.valueExpression = parts.base;
      final context = <String, num>{
        ...vars,
        if (area) 'danni': max(0, dannoTotaleBaseSenzaComandi()),
      };
      final roll = oculumResolveStructuredEffectRoll(
        effect,
        variables: context,
        subtraits: hiddenEyeStats,
        spentResources: paid,
        level: copy.natural ? activeCriticalLevel() : copy.level,
        grade: activeCriticalGrade(),
      );
      final negative =
          effect.mode == 'diminuzione' || effect.type.startsWith('rimuovi_');
      final amount = negative ? -roll.value.abs() : roll.value;
      effect
        ..recipient = 'nemico'
        ..valueExpression = '$amount'
        ..duration = '${max(0, roll.baseDuration + roll.durationBonus)}'
        ..includeLevel = false
        ..includeGrade = false
        ..diceExpression = '';
      if (effect.id.startsWith('corrosive_acid_spit_') &&
          original.duration == '3') {
        effect.duration =
            '${oculumAcidSpitDuration(normalizedCampaignDifficulty())}';
      }
      frozen.add({
        ...effect.toJson(),
        if (area && parts.perTargetBonus.isNotEmpty)
          'areaDamageBonusPerTarget': oculumEvaluateStructuredEffectValue(
            OculumStructuredEffect(valueExpression: parts.perTargetBonus),
            variables: context,
            subtraits: hiddenEyeStats,
            spentResources: paid,
          ),
      });
    }
    return frozen;
  }

  Future<void> _riteUseCopy(CharacterArt art, int index, _RitePage page) async {
    final copy = page.copy!;
    final anchor = _eivaAnchor(onlineCombatEncounterId);
    final owner = _eivaRoute;
    final route = owner is _EivaFightRoute ? owner : null;
    var committed = false;
    bool valid() =>
        !committed &&
        mounted &&
        anchor != null &&
        _riteCanEdit(art) &&
        _eivaSheetEditable(anchor) &&
        _eivaAnchor(onlineCombatEncounterId) == anchor &&
        (route == null ||
            identical(route, _eivaRoute) &&
                route.isActive &&
                !route.panels.closed) &&
        identical(art.riteGrimoire!._pages[index], page) &&
        _riteCopyReady(copy) &&
        _eivaAimValid(_eivaAim) &&
        !activeStructuredEffects.any(
          (entry) => entry['type'] == 'pending_target',
        );
    if (!valid() || onlineAttackTokens().isEmpty) return;
    Map<String, int>? reserved;
    final selected = await useConfiguredAbility(
      source: '${art.nome} · ${copy.title}',
      effects: copy.effects,
      cost: copy.cost,
      cooldown: copy.cooldown,
      valid: valid,
      paymentOnly: true,
      paymentSummary: Text(copy.text),
      commitPayment: (values) {
        reserved = Map.of(values);
        return true;
      },
    );
    final payment = reserved;
    if (!selected || payment == null || !valid()) return;
    bool available() => valid() && canPayArtSkillPayments(payment);
    if (!available()) return;
    late final List<Map<String, dynamic>> effects;
    try {
      effects = _riteFreeze(copy, payment);
    } on FormatException {
      aggiungiLog('Grimorio · Formula non disponibile per questa scheda.');
      return;
    }
    var minimum = 1, maximum = 1;
    for (final effect in copy.effects) {
      minimum = max(minimum, effect.minimumTargets);
      maximum = max(maximum, effect.maximumTargets);
    }
    final element = copy.effects
        .map((effect) => effect.elementType)
        .where((e) => e.isNotEmpty)
        .firstOrNull;
    final description = '${art.nome} · ${copy.title}';
    await planOnlineAttack(
      minimumTargets: minimum,
      maximumTargets: max(minimum, maximum),
      oculumPowered: (payment['oculum'] ?? 0) > 0,
      riteAttack: (
        name: description,
        summary: '$description · ${copy.price}\n${copy.text}',
        effects: effects,
        element: element == null ? '' : oculumNormalizeElementId(element),
        available: available,
        commit: () {
          if (!available() || !spendArtSkillPayments(payment)) return false;
          committed = true;
          copy.cooldown.activate();
          invalidateDerivedDataCaches();
          aggiungiLog('[GRIMORIO] $description · ${copy.price}.');
          programmaSalvataggio();
          scheduleRealtimeOculumChanged();
          notifyActiveSheetSummaryChanged();
          return true;
        },
      ),
    );
  }

  // Switching to the book incorporates the other Arts. Only the active
  // structured part of a borrowed form can run. Never re-equip the source,
  // unlock its Open, or apply a passive or a character-specific transition.
  bool _riteCanBorrow(CharacterArt art, ArtSkill skill, int level) {
    if (!art.incorporata ||
        art.switchPhase.isNotEmpty ||
        skill.resilienza != 0 ||
        skill.volonta != 0 ||
        skill.materia != 0 ||
        skill.oculum != 0 ||
        skill.danni != 0 ||
        skill.difesa != 0) {
      return false;
    }
    final effects = skill.effettiEvoluzione(level).where((e) => e.enabled);
    return effects.isNotEmpty &&
        effects.every(
          (e) =>
              !e.killSource &&
              !e.scaleMonsterWeakOpen &&
              (e.recipient == 'nemico'
                  ? _riteSupportedTarget(e)
                  : const {'se_stesso', 'alleato'}.contains(e.recipient) &&
                        const {
                          'scudo',
                          'cura',
                          'difesa',
                          'hp_temporanei',
                          'modifica_statistica',
                          'modifica_sottotratto',
                          'costrutto',
                        }.contains(e.type)),
        );
  }

  bool _riteFormFits(_RiteOwn own, int level, OculumCombatAbilityRole? role) {
    final art = own.art, skill = own.skill;
    return _riteOwnForm(art, skill, level) &&
        (art.inUso
            ? level >= skill.livello
            : _riteCanBorrow(art, skill, level)) &&
        combatArtFormAvailable(art, skill, level, fromGrimoire: true) &&
        monsterLootArtCanUse(art) &&
        (role == null ||
            oculumCombatAbilityRoles(
              oculumResolveAbilityEffects(
                skill.effettiEvoluzione(level),
                skill.testoEvoluzione(level),
                subtraits: hiddenEyeStats,
                investedOculum: true,
              ),
              explicitType: skill.tipoPerLivello(level),
              variables: formulaValueContext(),
            ).contains(role));
  }

  bool _riteFits(_RitePage page, OculumCombatAbilityRole? role) {
    if (page.copy case final copy?) {
      return (role == null || role == OculumCombatAbilityRole.attack) &&
          _riteCopyReady(copy) &&
          onlineAttackTokens().isNotEmpty &&
          !activeStructuredEffects.any(
            (entry) => entry['type'] == 'pending_target',
          );
    }
    final own = _riteBound(page);
    if (own == null) return false;
    for (var f = 1; f <= artMaxLevel(own.art); f++) {
      if (_riteFormFits(own, f, role)) return true;
    }
    return false;
  }

  Future<void> _riteUsePage(
    CharacterArt art,
    int index,
    _RitePage page,
    OculumCombatAbilityRole? role,
  ) async {
    bool valid() =>
        _riteCanEdit(art) &&
        identical(art.riteGrimoire!._pages[index], page) &&
        _eivaAimValid(_eivaAim);
    if (!valid() || !_riteFits(page, role)) return;
    if (page.copy != null) {
      await _riteUseCopy(art, index, page);
      return;
    }
    final own = _riteBound(page);
    if (own == null) return;
    final origin = _eivaAnchor(onlineCombatEncounterId);
    final sheet = currentSheetScrollId();
    final selected = own.art.inUso;
    await chooseCombatAbilityForm(
      art: own.art,
      artSkill: own.skill,
      grimoirePage: (f) =>
          valid() &&
          origin == _eivaAnchor(onlineCombatEncounterId) &&
          sheet == currentSheetScrollId() &&
          own.art.inUso == selected &&
          _riteBound(page) == own &&
          _riteFormFits(own, f, role),
    );
  }

  Future<void> _riteEditPage(
    CharacterArt art,
    int index,
    StateSetter refresh,
    eiva_settings.FightPanels? panels,
  ) async {
    if (!_riteCanEdit(art)) return;
    final book = art.riteGrimoire!;
    final old = book._pages[index];
    if (old?.copy?.cooldown.ready == false) return;
    final owner = currentSheetScrollId();
    final encounter = _eivaAnchor(onlineCombatEncounterId);
    final choices = _riteChoices(art, index).toList();
    final observed = index >= book.ownCapacity;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialog) {
        if (panels?.track(dialog) == false) return const SizedBox.shrink();
        return SimpleDialog(
          title: Text(
            'Pagina ${index + 1} · ${observed ? 'Viste' : 'Le tue Art'}',
          ),
          children: [
            if (choices.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Text(
                  observed
                      ? 'Nessuna nuova forma copiabile. Servono un attacco visibile e una Skill riconoscibile del catalogo.'
                      : 'Nessuna nuova Skill attiva nelle tue Art sbloccate.',
                ),
              ),
            for (final (i, option) in choices.indexed)
              SimpleDialogOption(
                key: ValueKey('grimoire-choice-$i'),
                onPressed: () => Navigator.pop(dialog, i),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (option.subtitle.isNotEmpty)
                      Text(
                        option.subtitle,
                        style: Theme.of(dialog).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            if (old != null)
              SimpleDialogOption(
                key: const ValueKey('grimoire-clear'),
                onPressed: () => Navigator.pop(dialog, -1),
                child: const Text('Svuota pagina'),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Annulla'),
            ),
          ],
        );
      },
    );
    if (picked == null ||
        panels?.closed == true ||
        !_riteCanEdit(art) ||
        owner != currentSheetScrollId() ||
        encounter != _eivaAnchor(onlineCombatEncounterId) ||
        !identical(book._pages[index], old)) {
      return;
    }
    _RitePage? next;
    if (picked >= 0) {
      final chosen = choices[picked].page;
      final live = _riteChoices(art, index)
          .where(
            (candidate) =>
                candidate.page.key == chosen.key &&
                candidate.page.own == chosen.own &&
                candidate.page.copy?.label == chosen.copy?.label &&
                candidate.page.copy?.catalogue == chosen.copy?.catalogue,
          )
          .singleOrNull;
      if (live == null) return;
      next = live.page;
      if (next.copy case final source?) {
        final copy = _riteCatalogueForm(source.label, source.catalogue);
        if (copy == null) return;
        next = _RitePage.observed(copy);
      }
    }
    if (!book._accepts(index, next)) return;
    setState(() => book._pages[index] = next);
    if (next?.copy != null) synchronizeFightStartCooldowns();
    refresh(() {});
    programmaSalvataggio();
  }

  Widget riteGrimoirePanel(CharacterArt art) => gothicPanel(
    child: StatefulBuilder(
      builder: (context, refresh) => _ritePages(art, refresh),
    ),
  );

  Widget _ritePages(
    CharacterArt art,
    StateSetter refresh, {
    OculumCombatAbilityRole? role,
    eiva_settings.FightPanels? panels,
    void Function(int, _RitePage)? use,
  }) {
    final book = art.riteGrimoire!;
    if (!_riteCanEdit(art)) return Text('${art.nome} · Pagine personali');
    Widget row(int i) {
      final page = book._pages[i];
      final own = page != null && page.copy == null ? _riteBound(page) : null;
      final copy = page?.copy;
      final locked = copy != null && !copy.cooldown.ready;
      final usable = page != null && _riteFits(page, role);
      final subtitle = locked
          ? 'Ricarica · ${copy.cooldown.remaining} ${copy.cooldown.unit}'
          : copy?.price ?? own?.art.nome ?? '';
      void edit() => unawaited(_riteEditPage(art, i, refresh, panels));
      final title =
          copy?.title ??
          own?.skill.nome ??
          (page == null ? 'Scegli una Skill' : 'Art non disponibile');
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: ValueKey('grimoire-use-$i'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 49),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  alignment: Alignment.centerLeft,
                ),
                onPressed: page == null
                    ? edit
                    : !usable
                    ? null
                    : () {
                        if (use != null) {
                          use(i, page);
                        } else {
                          unawaited(_riteUsePage(art, i, page, role));
                        }
                      },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i + 1} · $title',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(subtitle, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
            if (page != null)
              IconButton(
                key: ValueKey('grimoire-edit-$i'),
                tooltip: locked ? 'Attendi la ricarica' : 'Cambia pagina',
                onPressed: locked ? null : edit,
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${art.nome} · ${book.filled}/6',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        const Text('Le tue Art', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text(
          'Le pagine usano costi, requisiti e ricarica della Skill originale.',
        ),
        for (var i = 0; i < book.ownCapacity; i++) row(i),
        if (book.tricked) ...[
          const SizedBox(height: 14),
          const Text(
            'Viste in Fight',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const Text(
            'Scegli tra le ultime tre forme avversarie riconosciute. Usi i tuoi valori.',
          ),
          for (var i = book.ownCapacity; i < 6; i++) row(i),
        ],
      ],
    );
  }

  Future<void> _riteOpen(
    CharacterArt art,
    OculumCombatAbilityRole? role,
    eiva_settings.FightPanels? panels,
  ) async {
    if (!_riteCanEdit(art)) return;
    final original = _eivaAnchor(onlineCombatEncounterId);
    final selected = await showDialog<(int, _RitePage)>(
      context: context,
      builder: (dialog) {
        if (panels?.track(dialog) == false) return const SizedBox.shrink();
        return AlertDialog(
          contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 18,
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (_, refresh) => _ritePages(
                  art,
                  refresh,
                  role: role,
                  panels: panels,
                  use: (i, page) => Navigator.pop(dialog, (i, page)),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Chiudi'),
            ),
          ],
        );
      },
    );
    if (selected == null ||
        !mounted ||
        panels?.closed == true ||
        original != _eivaAnchor(onlineCombatEncounterId)) {
      return;
    }
    await _riteUsePage(art, selected.$1, selected.$2, role);
  }

  Iterable<_CombatQuickEntry> _riteGrimoireCommands(
    CharacterArt art,
    OculumCombatAbilityRole? role,
    eiva_settings.FightPanels? panels,
  ) sync* {
    if (!_riteCanEdit(art)) return;
    final book = art.riteGrimoire!;
    final roles = <OculumCombatAbilityRole>{OculumCombatAbilityRole.support};
    for (final kind in [
      OculumCombatAbilityRole.attack,
      OculumCombatAbilityRole.defense,
    ]) {
      if (role != null && role != kind) continue;
      if (book._pages.whereType<_RitePage>().any((p) => _riteFits(p, kind)) ||
          kind == OculumCombatAbilityRole.attack &&
              book.tricked &&
              _riteRecentForms().any((s) => !_riteRepeatedCopy(s))) {
        roles.add(kind);
      }
    }
    if (role != null && !roles.contains(role)) return;
    yield (
      origin: _CombatOrigin.arts,
      name: '${art.nome} · ${book.filled}/6',
      roles: roles,
      enabled: true,
      color: eyePupilGlowColor,
      hint: 'Sfoglia o modifica le pagine',
      details: null,
      use: () => unawaited(_riteOpen(art, role, panels)),
    );
  }
}
