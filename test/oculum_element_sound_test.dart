import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/fight/element_sound.dart';
import 'package:oculum/widgets/oculum_element_theme_registry.dart';

void main() {
  test(
    'Ogni elemento ha un suono distinto, anche Fango delle schede storiche',
    () {
      final ids = {...oculumElementThemePackIds.keys, 'fango'};
      final sounds = ids.map(elementSound).toSet();
      expect(sounds, isNot(contains(null)));
      expect(sounds, hasLength(ids.length));
      expect(sounds, elementSounds);
      for (final id in ids) {
        expect(elementSound(id), 'el_$id');
        expect(elementSound(' ${id.toUpperCase()} '), elementSound(id));
      }
    },
  );

  test('Nomi localizzati, accenti e alias dei tiri', () {
    expect(elementSound('non morto'), 'el_nonmorto');
    expect(elementSound('gravità'), 'el_gravita');
    expect(elementSound('Chaos'), 'el_caos');
    expect(elementSound('Healing'), 'el_cura');
    expect(elementSound('Ghiaccio'), 'el_gelo');
    expect(elementSound('ombra'), 'el_oscuro');
    expect(elementSound('elettrico'), 'el_fulmine');
    expect(elementSound('Fiamma'), 'el_fuoco');
  });

  test('Senza elemento riconosciuto rimane il solo suono della tecnica', () {
    for (final value in [
      '',
      ' ',
      '../fuoco',
      'file:///fuoco',
      'fuoco.mp3',
      'el_fuoco',
      'laser+gelo',
      'inventato',
    ]) {
      expect(elementSound(value), isNull, reason: value);
    }
  });
}
