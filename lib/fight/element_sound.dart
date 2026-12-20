import '../widgets/oculum_element_theme_registry.dart';

/// Audio follows the same canonical IDs as the artwork. Fango is also
/// supported by older sheets despite having no dedicated theme pack.
final elementSounds = Set<String>.unmodifiable({
  for (final id in oculumElementThemePackIds.keys) 'el_$id',
  'el_fango',
});

final _spaces = RegExp(r'[\s_-]+');

/// Untrusted, empty or custom names cannot become asset paths. The original
/// strike still plays if this additional elemental layer is absent.
String? elementSound(String element) {
  final id = element
      .trim()
      .toLowerCase()
      .replaceAll('à', 'a')
      .replaceAll(_spaces, '');
  final canonical = switch (id) {
    // Legacy crafted weapons and some online receipts still use Tagliente.
    // Normalize only the cue key; never rewrite a saved elemental preset.
    'fisicotaglio' ||
    'fisicotagliente' ||
    'tagliente' ||
    'lama' ||
    'blade' ||
    'slash' ||
    'slashing' ||
    'cutting' ||
    'lacerazione' => 'taglio',
    'fisicoperforante' => 'perforante',
    'fisicocontundente' => 'contundente',
    'ghiaccio' || 'ice' || 'frost' => 'gelo',
    'ombra' || 'dark' || 'shadow' => 'oscuro',
    'fiamma' || 'fire' => 'fuoco',
    'elettrico' || 'electric' || 'lightning' => 'fulmine',
    'aria' || 'wind' => 'vento',
    'water' => 'acqua',
    'earth' => 'terra',
    'luce' || 'light' => 'sacro',
    'chaos' => 'caos',
    'heal' || 'healing' => 'cura',
    _ => id,
  };
  final track = 'el_$canonical';
  return elementSounds.contains(track) ? track : null;
}
