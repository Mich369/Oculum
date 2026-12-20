part of '../../main.dart';

const _riteFormLevels = [0, 3, 6, 15, 20];
const _riteFormLabels = ['I', 'II', 'III', 'IV', 'V'];

enum _RiteStrength { emblem, fourth, fifth }

// Applies only while building fresh lessons. The catalog supplies either an
// integer or NdM+K. Keep its dice and adjust only the fixed component.
String _riteStrongerAmount(
  String base,
  _RiteStrength strength, {
  int variableCeiling = 0,
}) {
  final pieces = base.split('+');
  final flat = int.parse(pieces.last);
  final dice = pieces.length == 1 ? null : pieces.first.split('d');
  final average = dice == null
      ? flat + variableCeiling
      : int.parse(dice.first) * (int.parse(dice.last) + 1) / 2 + flat;
  final step = max(1, (average * .08).round());
  // A variable hit adds the actual investment. Form IV costs one extra
  // point and may match Emblem at its maximum. V starts just above it.
  final adjustment = switch (strength) {
    _RiteStrength.emblem => variableCeiling,
    _RiteStrength.fourth => variableCeiling > 0 ? -1 : 0,
    _RiteStrength.fifth => 1,
  };
  return '${dice == null ? '' : '${pieces.first}+'}${flat + step + adjustment}';
}

/// A new catalog choice only, before naming and assigning the Rito kind.
/// Never run this factory during loading, editing, import or level changes.
CharacterArt oculumRiteEvolve(CharacterArt art, {required bool defiled}) {
  final entry = _riteIndex[_riteKey(art.nome)];
  if (entry == null || art.riteKind.isNotEmpty) return art;
  final (element, school) = entry;
  final martial = school.martial;
  final prefix = 'rite:$element:${school.key}';
  final lessons = [school.first, school.second, school.third];
  final result = school.build(element);
  for (final (slot, lesson) in lessons.indexed) {
    final (move, name) = lesson;
    final skill = result.skills[slot];
    final resource = defiled ? move.resource(martial) : 'nessuna';
    for (var i = defiled ? 3 : 0; i < (defiled ? 5 : 3); i++) {
      final original = min(2, i);
      final form = i + 1;
      final strength = !defiled
          ? _RiteStrength.emblem
          : form == 4
          ? _RiteStrength.fourth
          : _RiteStrength.fifth;
      final minimum = defiled ? move.cost(2, martial) + i - 2 : 0;
      final maximum = minimum + (defiled && move == _RiteMove.hit ? 2 : 0);
      final price = !defiled
          ? 'Solo ricarica.'
          : 'Costo $minimum${maximum == minimum ? '' : '–$maximum'} ${oculumArtSkillCostResourceLabel(resource)}.';
      final spec = move.spec(
        element,
        original,
        '$prefix:$slot:$i',
        label: name,
        strength: strength,
        martial: martial,
      );
      final description =
          '${_riteFormLabels[i]} · Richiede livello ${_riteFormLevels[i]}. ${spec.text} $price';
      switch (form) {
        case 1:
          skill.evo1 = description;
        case 2:
          skill.evo2 = description;
        case 3:
          skill.evo3 = description;
        case 4:
          skill.evo4 = description;
        case 5:
          skill.evo5 = description;
      }
      skill.tipiPerLivello[i] = move.role;
      skill.impostaRisorsaCostoPerLivello(form, resource);
      skill.impostaLimitiOculumPerLivello(
        form,
        minimo: minimum,
        massimo: maximum,
      );
      skill.impostaAumentoMassimoOculumAttivo(form, false);
      skill.unlockRequirementsPerLevel[i] = {'level': _riteFormLevels[i]};
      skill.effettiPerLivello[i] = spec.effects;
      if (defiled) {
        skill.cooldownPerLivello[i] = OculumAbilityCooldown.fromJson(
          skill.cooldownPerLivello[original].toJson(),
        );
      }
    }
  }

  final move = school.finisher.$1;
  final release = move.spec(
    element,
    2,
    '$prefix:open',
    empowered: true,
    strength: defiled ? _RiteStrength.fifth : _RiteStrength.emblem,
    martial: martial,
  );
  final cost = defiled
      ? 'Costo ${move.cost(2, martial) + 2} ${oculumArtSkillCostResourceLabel(move.resource(martial))}.'
      : 'Solo ricarica.';
  final level = defiled ? _riteFormLevels.last : _riteFormLevels[2];
  result.openDescription = result.openDescription.replaceFirst(
    'Richiede livello 6.',
    'Richiede livello $level.',
  );
  result.openSkill = 'Richiede livello $level. ${release.text} $cost';
  result.openSkillEffects = release.effects;
  return result;
}

bool _riteUsesNoIntegrity(CharacterArt art) =>
    art.riteKind == 'emblem' ||
    (art.riteKind == 'defiled' && !art.hasIntegrity);

extension _RiteOpenAccess on _OculumHomePageState {
  // A Skill's livello is its currently selected form, which can later expire.
  // Read the permanent access requirements, never payment or cooldown state.
  bool _riteDefiledOpenAvailable(CharacterArt art) {
    if (!art.sbloccata ||
        art.skills.length < 3 ||
        !combatTextRequirementsMet(art.openDescription)) {
      return false;
    }
    final level = leggiNumero(livelloController);
    for (final skill in art.skills) {
      final text = skill.evo5.trim();
      if (text.isEmpty || text == '???' || !combatTextRequirementsMet(text)) {
        return false;
      }
      final requirements = skill.unlockRequirementsPerLevel[4];
      if (level < readIntValue(requirements['level'])) return false;
      // The generated lessons require just the level. Avoid rebuilding the
      // full progression ledger every time an Open badge is drawn.
      if (requirements.keys.any((key) => key != 'level') &&
          !progressionRequirementsMet(requirements)) {
        return false;
      }
    }
    return true;
  }
}
