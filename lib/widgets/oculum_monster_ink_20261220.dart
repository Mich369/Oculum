part of 'oculum_monster_theme.dart';

/// Cosmetic only. Nothing here changes the monster, its rewards, discovery
/// conditions or saved variant IDs. Framing applies only to the matching art.
typedef _BookPainting = ({
  String pigment,
  Color accent,
  String motif,
  Offset focus,
  Alignment anchor,
  double zoom,
});

const _bookPaintings = <String, _BookPainting>{
  'giullare_ossa_filo': (
    pigment: 'Ottone cremisi',
    accent: Color(0xffe99e68),
    motif: 'Campanello del giullare · mascella d’osso e nastri di velluto',
    focus: Offset(0.36, 0.262),
    anchor: Alignment(-0.37340, -0.85680),
    zoom: 2.25,
  ),
  'opalus': (
    pigment: 'Cobalto iridescente',
    accent: Color(0xff929ce7),
    motif: 'Scaglia d’Opalus · riflessi verdi tra due uncini di cobalto',
    focus: Offset(0.419, 0.458),
    anchor: Alignment(-0.25725, -0.24554),
    zoom: 1.52,
  ),
  'inspired_falena_sepolcro': (
    pigment: 'Indaco sepolcrale',
    accent: Color(0xffad99e7),
    motif: 'Cranio alato · orbite d’indaco e antenne d’osso',
    focus: Offset(0.41, 0.442),
    anchor: Alignment(-0.23668, -0.20193),
    zoom: 2.35,
  ),
  'inspired_pipistrello_iride': (
    pigment: 'Corniola',
    accent: Color(0xffec997d),
    motif: 'Iride alata · membrana d’avorio e bronzo',
    focus: Offset(0.458, 0.48),
    anchor: Alignment(-0.11886, -0.08348),
    zoom: 1.92,
  ),
  'lumaca_pelosa_seta': (
    pigment: 'Blu di seta',
    accent: Color(0xff9295ff),
    motif: 'Spirale di seta · guscio blu e ciuffi di miele',
    focus: Offset(0.282, 0.5),
    anchor: Alignment(-0.99725, 0.00000),
    zoom: 1.0,
  ),
  'pozzanghera_draconica': (
    pigment: 'Granato draconico',
    accent: Color(0xffea8689),
    motif: 'Fenditura del sentiero · scaglie di granato e cuore d’ambra',
    focus: Offset(0.338, 0.576),
    anchor: Alignment(-0.45088, 0.30400),
    zoom: 2.0,
  ),
  'inspired_occhio_vapore': (
    pigment: 'Verde petrolio',
    accent: Color(0xff5ed5ca),
    motif: 'Volute di vapore · due pupille nella fuliggine',
    focus: Offset(0.288, 0.336),
    anchor: Alignment(-0.67862, -0.98400),
    zoom: 1.5,
  ),
  'inspired_vespa_rovinata': (
    pigment: 'Rame di rovina',
    accent: Color(0xfff0a064),
    motif: 'Pungiglione di rame · filo teso e goccia di rubino',
    focus: Offset(0.62, 0.465),
    anchor: Alignment(0.33531, -0.14143),
    zoom: 1.98,
  ),
  'weak_horror_moscerino': (
    pigment: 'Ambra di candela',
    accent: Color(0xffffa25e),
    motif: 'Occhi di brace · cerchi d’ambra e ali sottili',
    focus: Offset(0.364, 0.57),
    anchor: Alignment(-0.39777, 0.31949),
    zoom: 1.78,
  ),
};

String? _bookIllustration(String id, String kind) =>
    _bookPaintings.containsKey(id)
    ? 'assets/oculum/home_art_authored/${kind}_${id}_ink_20261220.webp'
    : null;
