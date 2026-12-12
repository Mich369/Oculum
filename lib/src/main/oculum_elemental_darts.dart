part of '../../main.dart';

Set<String> oculumDartElements(Iterable<String> custom) => {
  for (final raw in [...oculumDefaultElementIds, 'buio', 'fango', ...custom])
    oculumNormalizeElementId(raw),
}..remove('sconosciuto');

// These are creation defaults only. A saved skill owns its editable effects.
String _dartCondition(String element) => switch (element) {
  'fuoco' || 'lava' || 'solare' || 'plasma' || 'laser' => 'bruciatura',
  'acqua' => 'rallentato',
  'nuvola' => 'vista_appannata',
  'gelo' => 'gelo',
  'fulmine' || 'energia' => 'elettrizzato',
  'vento' || 'tempo' || 'slime' || 'fango' => 'rallentato',
  'sonoro' || 'esplosivo' => 'assordato',
  'sangue' ||
  'taglio' ||
  'perforante' ||
  'proiettile' ||
  'cristallo' ||
  'bestiale' ||
  'osso' => 'sanguinamento',
  'acido' => 'corrosione_acida',
  'veleno' || 'radiazione' || 'vapium' => 'avvelenato',
  'terra' || 'roccia' || 'contundente' || 'gravita' => 'atterrato',
  'radice' || 'natura' || 'pianta' => 'immobilizzato',
  'sogno' || 'psichico' || 'caos' || 'spazio' => 'confusione',
  'sacro' || 'angelico' || 'stella' || 'benedizione' => 'accecato',
  'cenere' || 'buio' || 'oscuro' || 'lunare' => 'vista_appannata',
  'postea' || 'tecnologia' => 'interferenza',
  'demoniaco' || 'diabolico' || 'nonmorto' => 'paura',
  'magia' || 'oculum' => 'oculum_instabile',
  'vuoto' || 'spirituale' => 'silenziato',
  'maledizione' || 'corrotto' => 'maledetto',
  'metallo' || 'fisico' || 'vero' => 'esposto',
  'necrotico' => 'rinsecchito',
  _ => 'indebolito',
};

CharacterSkill oculumElementalDart(String raw) {
  final element = oculumNormalizeElementId(raw);
  final id = 'dardo_elementale_$element';
  final state = _dartCondition(element);
  final condition = oculumConditionDefinition(state)!.nameIt;
  const bands = [
    ('I', 1, 3, '1', 20),
    ('II', 4, 6, '1.5', 19),
    ('III', 7, 30, '2', 18),
  ];
  return CharacterSkill(
    id: id,
    nome: 'Dardo elementale · ${oculumElementDisplayIt(element)}',
    tipo: 'Attacco',
    costo: '1–30 Oculum',
    cooldown: '0',
    descrizione: 'Somma il bonus al tiro di danno una sola volta.',
    forme: [
      for (final (name, lo, hi, factor, natural) in bands)
        CharacterSkillForm(
          nome: name,
          tipo: 'Attacco',
          livello: '0',
          costo: '$lo–$hi Oculum',
          descrizione:
              'Aggiungi al tiro di danno la spesa in Oculum × ${factor.replaceAll('.', ',')}, '
              'arrotondata per eccesso. Se il bersaglio perde Vita e il d20 '
              'naturale è almeno $natural, applica $condition per 1d4 turni.',
          oculumMinimoUtilizzabile: lo,
          oculumMassimoUtilizzabile: hi,
          aumentoMassimoOculumAttivo: false,
          costoStrutturato: OculumSkillCost(
            variable: true,
            amountExpression: '$lo',
            minimum: lo,
            maximum: hi,
          ),
          effettiStrutturati: [
            OculumStructuredEffect(
              id: '${id}_${name}_danno',
              type: 'danno',
              mode: 'prossima_azione',
              recipient: 'nemico',
              elementType: element,
              valueExpression: 'oculum_spent*$factor',
            ),
            OculumStructuredEffect(
              id: '${id}_${name}_stato',
              type: 'stato',
              recipient: 'nemico',
              appliedState: state,
              valueExpression: '1',
              duration: '1d4',
              requiresHpDamage: true,
              minimumNaturalD20: natural,
            ),
          ],
        ),
    ],
  );
}
