part of 'monster_book.dart';

// Reference images describe a mood; these silhouettes and details belong to Oculum.
const _originalFaunaDescriptions = <String, String>{
  'adoratore_bestia':
      'Un umano soggiogato dalla Bestia, un Eiva potentissimo. Due mezze maschere di argilla verde coprono zigomi e bocca, lasciando scoperta la fronte segnata dal sigillo del padrone. Il torso è avvolto da corde di canapa e piastre di corteccia; un grembiule color malva e fasce grigie proteggono le gambe. Una mano porta anelli d’osso, l’altra resta nuda per toccare il terreno prima di combattere. Alle sue spalle si manifesta la Bestia come uno stand grande, semitrasparente ma ben riconoscibile, color indaco e malva, dal volto largo e ferino. È la manifestazione del controllo, non una creatura separata. Protegge la Bestia e uccide per suo conto.',
  'teschio_monaco':
      'Uno scheletro minuto con un cranio stretto e un piccolo disco di bronzo inserito nella fronte. Le costole sono legate da lacci verdi; una sola manica lunga color cenere scende dal gomito sinistro, mentre una gonna di fasce corte lascia libere le ginocchia. Cammina quasi senza appoggiare i talloni. Il Ki Mortale verde si raccoglie in anelli attorno ai polsi e alle caviglie, poi si tende in filamenti durante palmi e calci. Ha due Schivate Oculum. La sua disciplina è leggibile nelle incisioni consumate sulle dita.',
  'teschio_quattro_lame':
      'Uno scheletro dai quattro arti superiori disposti su due coppie di scapole. Il cranio è diviso da una cucitura di filo rame; un velo blu sbiadito è annodato alla mandibola. Le due mani alte impugnano lame larghe quasi rettangolari, quelle basse falcetti corti con il dorso seghettato. Una cintura di anelli ossei scandisce il ritmo dei colpi. Avanza basso sulle ginocchia, tenendo le quattro punte ad altezze differenti. Le quattro braccia sono il punto debole; spezzarle tutte prima di ucciderlo consente di recuperare la Spada Osso.',
  'teschio_mostruoso':
      'Uno scheletro a quattro braccia con una cresta cranica alta e squadrata e una grande mascella aperta. Il torace si chiude in una gabbia ossea quasi circolare; il bacino stretto sostiene due gambe lunghe e piedi artigliati. Gli artigli delle quattro mani sono ricavati da falangi saldate, non da lame impugnate. Piccole pietre scure tintinnano tra le costole quando corre. Non possiede Oculum né Art Oculum: combatte usando il corpo e abilità con costi di Materia o recupero a cooldown.',
  'ogor':
      'Un custode pesante costruito con placche d’osso color avorio e ceramica nera, raccolte attorno a uno scheletro corto e largo. Una corona di tre punte smussate circonda la testa; il viso è una lastra senza bocca con due fessure oblique. Gli avambracci terminano in grandi mani piatte, adatte a schiantare. Sul petto due valve ossee si aprono su un nucleo di Oculum VIOLA, che non diventa mai azzurro. La corazza dimezza ogni colpo tranne Precisione mirata al nucleo già individuato. Tre colpi riusciti al nucleo lo rompono e impediscono il raggio finché non viene riparato.',
  'teirak':
      'Un Mini Boss runico dalla sagoma larga e inclinata in avanti. Il corpo è un intreccio di costole pietrificate e piastre scure, sospeso su due gambe corte; sei piccole braccia d’osso reggono dischi incisi dietro le spalle. Due braccia principali terminano in lunghi strumenti ricurvi simili a chiavi. La testa è nascosta in un cappuccio di ceramica spezzata. Rune viola si accendono una dopo l’altra sul torace e sui dischi, evocando versioni molto forti delle magie dei mostri. Al 60% Vita o meno le rune attivano Ricordo Vitale per sei turni, una volta per scontro; i critici velano la Vitalità del bersaglio per tre turni.',
  'laer':
      'Uno spadaccino prodigio dal corpo sottile e dalle giunture molto mobili. Una corazza di lamelle color ferro pioggia lascia intravedere fasce di lino indaco. La maschera copre solo la metà superiore del volto; sul lato destro scende una piccola catena di anelli aperti. Una mantellina corta, tagliata in due, segue le torsioni delle spalle. La spada è lunga e asimmetrica, con una scanalatura color rame lungo il dorso e una guardia ad arco singolo. Laer sa contorcersi con agilità innaturale: +15 Riflessi. Il tiro Spada usa metà Volontà per difetto +10, e il totale aumenta i Danni. Il +10 appartiene alla sua maestria.',
  'manichino_spada':
      'Una spada senziente muove un cadavere ricucito in un cappotto di stoffa nera e lamine di rame ossidato. Il capo è una maschera lignea liscia, priva di bocca, con una crepa verticale da cui filtra luce viola. Una spalla è molto più alta dell’altra; fili sottili percorrono gomiti e ginocchia come tendini aggiunti. La lama vera è incastonata nell’avambraccio sinistro: la guardia custodisce un piccolo occhio viola, mentre il braccio destro termina in una mano d’osso. La spada rende il cadavere più resistente e agile e guida l’Art da battaglia: Tagli rapidi, Difesa aumentata, Spada al 100%.',
  'scostubanditi':
      'Piccoli banditi roditori dal muso corto e dalla pelliccia screziata color ardesia e crema. Hanno orecchie tonde, cappucci di feltro a punta piegata e giacche senza maniche piene di tasche rattoppate. Ogni fucile è composto da legno chiaro, un tubo d’ottone e una cinghia troppo lunga, che trascinano camminando. Si insultano fra loro prima di insultare i viaggiatori; combattono con il calcio dell’arma o sparando. I loro colpi sono tutti non letali: lasciano le vittime a una Vita e rubano il 75% degli Obser personali. Disarmati infliggono metà Danni.',
  'granscostumato':
      'Uno Scostubandito gigantesco e molto muscoloso, con orecchie tonde, muso corto da roditore, baffi e folto pelo grigio ferro. Una striscia ambrata scende dalla fronte al petto. La criniera folta incornicia collo e spalle; la giacca senza maniche rattoppata lascia visibili braccia massicce e muscoli definiti. Porta una protezione di cuoio irrigidito su una sola spalla e pantaloni larghi blu scuro trattenuti da due cinture. Impugna un cannone corto e larghissimo con una sola mano, usando la maniglia inferiore; può portarlo anche sulla spalla e tiene libera l’altra mano. La coda è corta. Ogni colpo è accompagnato da un insulto, ma non misura la propria forza. $_granAccidentIt Se la vittima muore esclama «oh merda l’ho rotto». È fragile alle armi da fuoco.',
  'sempre_verde':
      'Un custode snello vestito di strisce di foglie cerate e stoffa verde oliva. Una maschera piatta di legno chiaro, incisa con tre linee oblique, nasconde il volto sotto un cappuccio corto. Sulle spalle crescono piccoli ciuffi di muschio; sottili fili color rame legano i polsi e le caviglie. Porta una lama a mezzaluna e un coltello dentato, differenti tra loro. Prima di muoversi resta immobile come un cespuglio fra la nebbia. La maschera è il punto debole. Un colpo che danneggia soltanto l’anima consente di recuperare il suo costume senza lacerarlo.',
};
MonsterBookEntry _originalFaunaEntry(MonsterBookEntry entry) {
  final description = _originalFaunaDescriptions[entry.id];
  return description == null
      ? entry
      : entry.copyWith(
          descIt: description,
          descEn: switch (entry.id) {
            'scostubanditi' =>
              'Small slate-and-cream rodents with round ears and pointed felt hoods. '
              'They carry brass rifles on trailing straps and trade insults as readily as blows. '
              'Their shots and rifle-butt strikes are nonlethal. Victims wake up at 1 HP '
              'with 75% of their personal Obser gone. Disarmed bandits deal half damage.',
            'granscostumato' =>
              'This massive iron-grey bandit has round ears, an amber stripe down its chest '
              'and a short, wide cannon it carries on one shoulder. It taunts its enemies '
              'and misjudges its strength. $_granAccidentEn '
              'When it kills by accident, it cries out “Oh shit, I broke it!” '
              'It is vulnerable to firearms.',
            _ => description,
          },
        );
}
