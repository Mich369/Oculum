// Shared immutable monster seeds. Historical IDs remain unchanged.

class HeroMonster {
  const HeroMonster(
    this.id,
    this.name,
    this.description,
    this.family,
    this.role,
    this.locations, {
    this.weapon = '',
    this.boss = false,
    this.mini = false,
  });
  final String id, name, description, family, role, weapon;
  final List<String> locations;
  final bool boss, mini;
}

const heroMonsters = <HeroMonster>[
  HeroMonster(
    'lupo',
    'Lupo Scorticato',
    'Il pelo nasconde cicatrici fresche.',
    'Taglio',
    'hunter',
    ['Foresta', 'Villaggio'],
  ),
  HeroMonster(
    'cervello',
    'Cervello Errante',
    'Cerca un cranio ancora caldo.',
    'Mente',
    'brain',
    ['Dungeon', 'Landa Nera', 'Città'],
  ),
  HeroMonster(
    'capo_cervelli',
    'Capo dei Cervelli',
    'La colonia pulsa al suo ritmo.',
    'Mente',
    'beam',
    ['Dungeon', 'Landa Nera'],
    boss: true,
  ),
  HeroMonster(
    'diverso_tank',
    'Diverso Muraglia',
    'Ossa intrecciate chiudono il sentiero.',
    'Impatto',
    'tank',
    ['Landa Nera', 'Foresta', 'Dungeon'],
  ),
  HeroMonster(
    'diverso_assalto',
    'Diverso Segugio',
    'Corre sulle proprie nocche.',
    'Taglio',
    'assault',
    ['Landa Nera', 'Foresta', 'Dungeon'],
  ),
  HeroMonster(
    'diverso_lancia',
    'Diverso Portalance',
    'Ha imparato a impugnare ciò che lo trafisse.',
    'Perforazione',
    'armed',
    ['Landa Nera', 'Dungeon'],
    weapon: 'Lancia',
  ),
  HeroMonster(
    'diverso_ascia',
    'Diverso Spaccaporte',
    'Trascina un’ascia più vecchia del suo volto.',
    'Taglio',
    'armed',
    ['Landa Nera', 'Città'],
    weapon: 'Ascia',
  ),
  HeroMonster(
    'alce',
    'Alce dagli Occhi Ciechi',
    'Le corna tremano a ogni tuo respiro.',
    'Impatto',
    'elk',
    ['Foresta', 'Landa Nera'],
    mini: true,
  ),
  HeroMonster(
    'rosso',
    'Corrotto Rosso',
    'Sotto la pelle qualcosa cerca una via d’uscita.',
    'Corruzione',
    'transform',
    ['Città'],
  ),
  HeroMonster(
    'eiva',
    'Eiva della Carne Bianca',
    'Dieci cicatrici, dieci vite consumate.',
    'Corruzione',
    'eiva',
    ['Città', 'Landa Nera'],
    boss: true,
  ),
  HeroMonster(
    'ossa',
    'Raccoglitore d’Ossa',
    'Tra gli alberi bianchi trascina resti umani.',
    'Perforazione',
    'guard',
    ['Landa Nera', 'Dungeon'],
  ),
  HeroMonster(
    'carne',
    'Radice di Carne',
    'Il terreno nero respira sotto i tuoi piedi.',
    'Veleno',
    'root',
    ['Landa Nera'],
  ),
  HeroMonster(
    'brace',
    'Sacrestano di Brace',
    'Benedice con mani ancora in fiamme.',
    'Fuoco',
    'burn',
    ['Dungeon', 'Landa Nera'],
  ),
  HeroMonster(
    'guardia',
    'Guardia Senza Turno',
    'Nessuno le ha detto che la prigione è caduta.',
    'Taglio',
    'armed',
    ['Dungeon', 'Città'],
    weapon: 'Spada',
  ),
];

const heroMonsterTechniques = <String, List<(String, String)>>{
  'brain': [
    ('Presa Cranica', 'Confondi il bersaglio e consumi 1 Oculum.'),
    ('Ospite Rubato', 'Passi a un ospite: +2 Scudo e +2 danno per due turni.'),
    ('Interferenza', 'Disturbi la Volontà del bersaglio: −2 al tiro.'),
  ],
  'beam': [
    (
      'Raggio del Capo',
      'Infliggi il doppio del danno; 18 naturale ignora Scudo, 20 naturale anche Difesa.',
    ),
    ('Comando di Colonia', 'Coordini gli ospiti della colonia.'),
    ('Interferenza Sovrana', 'Confondi il bersaglio prima del raggio.'),
  ],
  'elk': [
    ('Incornata', 'Aumenti il danno di +20. CD 2 turni.'),
    (
      'Ascolto Cieco',
      'Percepisci Oculum e rumori; il silenzio ostacola la tua caccia.',
    ),
    (
      'Corna Spezzate',
      'Le tue corna possono diventare un componente arma: +15 danno.',
    ),
  ],
  'tank': [
    ('Muro Vivente', 'La tua carne resiste; infliggi meno danni.'),
    ('Blocco', 'Rendi Legato chi tenta di passarti accanto.'),
    ('Ossa a Scudo', 'Proteggi la tua posizione con Materia superiore.'),
  ],
  'assault': [
    ('Pressione', 'Il tuo assalto infligge +2 danni.'),
    ('Inseguimento', 'Aumenti di 2 la difficoltà della fuga.'),
    ('Passo Affamato', 'Insegui il bersaglio attraverso la zona.'),
  ],
  'armed': [
    ('Arma Reale', 'La tua arma modifica il danno: Ascia +3, altre armi +1.'),
    ('Punta Ferma', 'La Lancia rende Legato il bersaglio.'),
    (
      'Ferita Aperta',
      'Il colpo può causare Sanguinante: contrasto di Resilienza.',
    ),
  ],
  'transform': [
    ('Seconda Pelle', 'A metà Vita ti trasformi: +3 Scudo e +2 danno.'),
    ('Voce dell’Eiva', 'La trasformazione aumenta la Corruzione.'),
    ('Contagio', 'Porti il segno di una creatura oltre il livello 9.'),
  ],
  'eiva': [
    ('Corruzione Rossa', 'Ogni ferita aumenta la Corruzione.'),
    ('Decima Cicatrice', 'La tua evoluzione ha superato il livello 9.'),
    (
      'Carne Sovrana',
      'La tua crescita da Boss ottiene +12 punti ogni tre livelli.',
    ),
  ],
  'guard': [
    ('Raccolta d’Ossa', 'Recuperi 1 Scudo a ogni turno.'),
    ('Punta Bianca', 'Le ferite perforanti possono causare Sanguinante.'),
    ('Custode', 'Difendi il passaggio tra le ossa.'),
  ],
  'root': [
    ('Radici', 'Rendi Legato il bersaglio.'),
    ('Linfa Guasta', 'Il tuo attacco appartiene alla famiglia Veleno.'),
    ('Carne della Landa', 'Nascondi il corpo sotto il terreno nero.'),
  ],
  'burn': [
    ('Mani di Brace', 'Quando ferisci applichi Brucia per due turni.'),
    ('Benedizione Cava', 'Il tuo attacco appartiene alla famiglia Fuoco.'),
    ('Veglia', 'Controlli il passaggio al tempio distrutto.'),
  ],
  'hunter': [
    ('Morso', 'Le tue ferite possono causare Sanguinante.'),
    ('Fiuto', 'Insegui chi fugge dal tuo territorio.'),
    ('Caccia', 'Affronti chi attraversa il sentiero.'),
  ],
};

/// Scenario changes are used by event selection, encounter roles and loot.
