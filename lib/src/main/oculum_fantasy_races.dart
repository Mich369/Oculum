part of '../../main.dart';

/// Il valore unitario indica l’affinità. Il Rito applica il bonus di
/// difficoltà alla creazione, senza ricalcolarlo al caricamento.
const List<OculumStarterChoice> oculumFantasyRaces = [
  OculumStarterChoice(
    id: 'umano',
    nome: 'Umano',
    volonta: 1,
    descrizione:
        'Tra i palazzi di Lost Town alta e i condotti dei quartieri bassi hai imparato a cambiare strada senza perdere di vista la meta. Chi ti aspetta dall’altra parte della città?',
  ),
  OculumStarterChoice(
    id: 'elfo',
    nome: 'Elfo',
    oculum: 1,
    descrizione:
        'Le tue orecchie affusolate portano i segni della tua casata. Riconosci nel vento le melodie delle fronde. Quale ricordo affideresti a un albero prima di partire?',
  ),
  OculumStarterChoice(
    id: 'nano',
    nome: 'Nano',
    resilienza: 1,
    descrizione:
        'Hai un corpo compatto e mani abituate alla pietra. Sul metallo che porti con te è inciso il nome della tua prima casa. Perché hai lasciato le sue gallerie?',
  ),
  OculumStarterChoice(
    id: 'orco',
    nome: 'Orco',
    materia: 1,
    descrizione:
        'Le zanne sporgenti e le spalle larghe ti rendono riconoscibile anche da lontano. Hai imparato a misurare la tua forza. A chi hai promesso di usarla in sua difesa?',
  ),
  OculumStarterChoice(
    id: 'gnomo',
    nome: 'Gnomo',
    materia: 1,
    descrizione:
        'Di statura minuta, custodisci in tasca un meccanismo che nessuno ha mai visto funzionare. Cosa dovrebbe accadere quando riuscirai a metterlo in moto?',
  ),
  OculumStarterChoice(
    id: 'halfling',
    nome: 'Halfling',
    oculum: 1,
    descrizione:
        'Il tuo passo leggero si perde nel frastuono dei mercati. Da quando hai lasciato casa, il tuo portafortuna si scalda a ogni bivio. Quale sentiero hai sempre evitato?',
  ),
  OculumStarterChoice(
    id: 'mezzelfo',
    nome: 'Mezzelfo',
    volonta: 1,
    descrizione:
        'Le tue origini umane ed elfiche si incontrano in un canto che conosci in entrambe le lingue. Perché la strofa finale racconta storie diverse?',
  ),
  OculumStarterChoice(
    id: 'mezzorco',
    nome: 'Mezzorco',
    resilienza: 1,
    descrizione:
        'Hai radici umane e orchesche. Sul bracciale che indossi si intrecciano i simboli delle tue famiglie. Chi ha tentato di cancellarne uno?',
  ),
  OculumStarterChoice(
    id: 'doppelganger',
    nome: 'Doppelganger',
    oculum: 1,
    descrizione:
        'I volti che hai assunto tornano a visitarti nei sogni. Quale dettaglio del tuo vero aspetto resta riconoscibile anche dietro la maschera più fedele?',
  ),
];

// Solo dati immutabili. Gli oggetti runtime devono essere indipendenti
// fra schede, anche in caso di identica selezione.
const _fantasyTechniques = {
  'umano': (
    profile: 'versatile',
    strike: ('Affondo di strada', 'perforante'),
    guard: 'Guardia della sentinella',
    knack: ('Sangue freddo', 'fermezza'),
    burst: ('Scintilla dei condotti', 'fulmine'),
    shield: 'Sigillo di rame',
    heal: 'Soccorso di vicolo',
  ),
  'elfo': (
    profile: 'mistico',
    strike: ('Spina silente', 'perforante'),
    guard: 'Danza dei salici',
    knack: ('Ascolto del bosco', 'percezione'),
    burst: ('Radice pungente', 'natura'),
    shield: 'Corteccia d’argento',
    heal: 'Rugiada del mattino',
  ),
  'nano': (
    profile: 'guardiano',
    strike: ('Battito d’incudine', 'contundente'),
    guard: 'Presa di granito',
    knack: ('Fiato di miniera', 'resistenza'),
    burst: ('Scheggia del sottosuolo', 'roccia'),
    shield: 'Volta di ferro',
    heal: 'Balsamo di forgia',
  ),
  'orco': (
    profile: 'incursore',
    strike: ('Fendente di zanna', 'taglio'),
    guard: 'Spalle al vento',
    knack: ('Nervo di gigante', 'forza'),
    burst: ('Brace del clan', 'fuoco'),
    shield: 'Pelle di cenere',
    heal: 'Impacco del cacciatore',
  ),
  'gnomo': (
    profile: 'mistico',
    strike: ('Scatto a molla', 'contundente'),
    guard: 'Contropeso',
    knack: ('Occhio di calibro', 'precisione'),
    burst: ('Risonanza d’ottone', 'sonoro'),
    shield: 'Guscio a ingranaggi',
    heal: 'Sutura a spirale',
  ),
  'halfling': (
    profile: 'custode',
    strike: ('Ciottolo di fionda', 'contundente'),
    guard: 'Riparo tra le ombre',
    knack: ('Passo di lepre', 'riflessi'),
    burst: ('Fischio di burrasca', 'vento'),
    shield: 'Mantello dei crocevia',
    heal: 'Erbe del viandante',
  ),
  'mezzelfo': (
    profile: 'custode',
    strike: ('Lama del confine', 'taglio'),
    guard: 'Ritmo spezzato',
    knack: ('Armonia delle voci', 'concentrazione'),
    burst: ('Nota del crepuscolo', 'luna'),
    shield: 'Velo del vespro',
    heal: 'Canto del ritorno',
  ),
  'mezzorco': (
    profile: 'incursore',
    strike: ('Spallata del varco', 'contundente'),
    guard: 'Piede saldo',
    knack: ('Tenacia del sangue', 'adattamento'),
    burst: ('Rombo della faglia', 'terra'),
    shield: 'Armatura degli avi',
    heal: 'Patto del focolare',
  ),
  'doppelganger': (
    profile: 'versatile',
    strike: ('Fendente speculare', 'taglio'),
    guard: 'Parata riflessa',
    knack: ('Mimesi muscolare', 'controllo_corporeo'),
    burst: ('Ombra inversa', 'buio'),
    shield: 'Pelle di specchio',
    heal: 'Eco del battito',
  ),
};

List<TitleExtraSkillEntry> oculumFantasySkills(String raceId) {
  final pool = _fantasyTechniques[raceId];
  if (pool == null) return [];

  TitleExtraSkillEntry skill(
    String key,
    String name,
    String description,
    String role,
    String type,
    int amount, {
    bool magic = false,
    String element = '',
    String target = '',
    String mode = 'immediato',
    String duration = '',
    String recipient = 'se_stesso',
  }) {
    final turns = magic ? 4 : 3;
    final cost = magic ? 2 : 0;
    return TitleExtraSkillEntry(
      nome: name,
      descrizione:
          '$description ${magic ? 'Costo 2 Oculum' : 'Senza costo'}. '
          'Recupero in $turns turni.',
      combatRole: role,
      cost: OculumSkillCost(
        resource: magic ? 'oculum' : 'nessuna',
        amountExpression: '$cost',
        minimum: cost,
        maximum: cost,
      ),
      cooldown: OculumAbilityCooldown(amount: turns),
      effects: [
        OculumStructuredEffect(
          id: 'fantasy_${raceId}_$key',
          type: type,
          target: target,
          resource: type == 'cura' ? 'vita' : '',
          valueExpression: '$amount',
          elementType: element,
          recipient: recipient,
          mode: mode,
          duration: duration,
        ),
      ],
    );
  }

  final (strike, guard, burst, shield, heal) = switch (pool.profile) {
    'guardiano' => (3, 4, 6, 8, 4),
    'incursore' => (5, 2, 8, 6, 4),
    'mistico' => (3, 4, 8, 5, 5),
    'custode' => (4, 3, 5, 6, 7),
    _ => (4, 3, 7, 6, 5),
  };
  return [
    skill(
      'strike',
      pool.strike.$1,
      'Al prossimo attacco aggiungi $strike danni di tipo ${pool.strike.$2}.',
      'attacco',
      'danno',
      strike,
      element: pool.strike.$2,
      mode: 'prossima_azione',
    ),
    skill(
      'guard',
      pool.guard,
      'Ottieni +$guard Difesa per 2 turni.',
      'difesa',
      'difesa',
      guard,
      target: 'difesa',
      mode: 'temporaneo',
      duration: '2',
    ),
    skill(
      'knack',
      pool.knack.$1,
      'Ottieni +3 a ${pool.knack.$2.replaceAll('_', ' ')} per 2 turni.',
      'difesa',
      'modifica_sottotratto',
      3,
      target: pool.knack.$2,
      mode: 'aumento',
      duration: '2',
    ),
    skill(
      'burst',
      pool.burst.$1,
      'Al prossimo attacco aggiungi $burst danni di tipo ${pool.burst.$2}.',
      'attacco',
      'danno',
      burst,
      magic: true,
      element: pool.burst.$2,
      mode: 'prossima_azione',
    ),
    skill(
      'shield',
      pool.shield,
      'Ottieni $shield punti di Scudo normale.',
      'difesa',
      'scudo',
      shield,
      magic: true,
    ),
    skill(
      'heal',
      pool.heal,
      'Un alleato recupera $heal Vita entro il suo massimo.',
      'supporto',
      'cura',
      heal,
      magic: true,
      recipient: 'alleato',
    ),
  ];
}
