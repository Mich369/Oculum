part of 'monster_book.dart';

const oculumVentusId = 'ventus';

// The Fight owns the cores and the single Open. They are neither separate
// Book species nor skills that can be cast again from the generated Art.
const _ventusMonster = MonsterBookEntry(
  id: oculumVentusId,
  nameIt: 'Ventus',
  nameEn: 'Ventus',
  descIt:
      'Ventus, Signore delle quattro correnti, piega il Vento attorno a quattro '
      'nuclei volanti. Alla comparsa ciascuno ha 100 Vita più metà della Vita '
      'attuale più alta della squadra, arrotondata per eccesso. Basta un nucleo '
      'vivo per renderlo intangibile. Una sola volta nello scontro può usare '
      'l’Open per creare un quinto nucleo con 50 Vita più la Vita massima '
      'più alta della squadra in quel momento. Anche quando è tangibile, '
      'Ventus subisce il 75% di danni fisici in meno.',
  descEn:
      'Ventus, Lord of the Four Currents, bends the wind around four flying '
      'cores. Each starts with 100 HP plus half the highest current HP in the '
      'party, rounded up. While any core survives, Ventus is intangible. '
      'Once per fight, his Open creates a fifth core with 50 HP plus the '
      'highest maximum HP in the party at that moment. Even when tangible, '
      'Ventus takes 75% less physical damage.',
  weakPointIt: 'Distruggi tutti i nuclei volanti per rendere tangibile Ventus.',
  weakPointEn: 'Destroy every flying core to make Ventus tangible.',
  elementId: 'vento',
  spriteAssetPath: '',
  isMiniBoss: false,
  isBoss: true,
  isNullFateless: false,
  // Use the Element Collector's starting profile without its combat bonuses.
  stats: {
    'level': 0,
    'resilienza': 10,
    'volonta': 10,
    'materia': 5,
    'oculum': 15,
  },
  damageResistancePresets: {
    'fisico': 'Resistenza Semi Perfetta',
    'taglio': 'Resistenza Semi Perfetta',
    'perforante': 'Resistenza Semi Perfetta',
    'contundente': 'Resistenza Semi Perfetta',
  },
  encounterRules: {
    'authoredCanonical': true,
    'solitaryEncounter': true,
    'hasAnatomicalWeakPoint': false,
    'naturalAttitude':
        'Divide la squadra con scatti controvento e attira chi si allontana '
        'dai compagni nella traiettoria dei tornado.',
  },
  skillIds: ['ventus_dash', 'ventus_tornado', 'ventus_corrente'],
);

// Turn-based equivalents of the dash and the pursuing tornado. The Master
// resolves the pull on the map. Only timed, defendable conditions are applied.
final _ventusTechniques = <String, MonsterConcreteTechnique>{
  'ventus_dash': _planarMove(
    'Scatto controvento',
    'Scatti contro un avversario. Se lo colpisci, la corrente si inverte '
        'sotto i suoi piedi e lo rallenta per un turno',
    'vento',
    'danno',
    [
      for (final base in [4, 10, 16])
        [
          MonsterTechniqueEffect(
            'danno',
            '$base+oculum_spent',
            mode: 'prossima_azione',
            duration: '',
          ),
          const MonsterTechniqueEffect(
            'stato',
            '1',
            target: 'rallentato',
            recipient: 'nemico',
            maximumTargets: 1,
          ),
        ],
    ],
    cd: [2, 3, 4],
  ),
  'ventus_tornado': _planarMove(
    'Tornado di richiamo',
    'Un tornado insegue un avversario. Se lo colpisce, lo trascina verso di te '
        'e lo immobilizza per un turno. Il Master risolve lo spostamento sulla mappa',
    'vento',
    'controllo',
    [
      for (final damage in [2, 4, 6])
        [
          MonsterTechniqueEffect(
            'danno',
            '$damage',
            mode: 'prossima_azione',
            duration: '',
          ),
          const MonsterTechniqueEffect(
            'stato',
            '1',
            target: 'immobilizzato',
            recipient: 'nemico',
            maximumTargets: 1,
          ),
        ],
    ],
    minimums: [1, 2, 3],
    maximums: [1, 2, 3],
    cd: [3, 3, 4],
  ),
  'ventus_corrente': _planarMove(
    'Passo nella scia',
    'Pieghi il Vento alle tue spalle e cambi posizione. La scia che ti '
        'accelera devia i colpi per un turno',
    'vento',
    'difesa',
    [
      for (var form = 0; form < 3; form++)
        [
          MonsterTechniqueEffect('difesa', '${3 + form * 2}'),
          MonsterTechniqueEffect(
            'modifica_sottotratto',
            '${4 + form * 3}',
            target: 'movimento',
          ),
        ],
    ],
    minimums: [1, 2, 3],
    maximums: [1, 2, 3],
    cd: [2, 3, 3],
  ),
};
