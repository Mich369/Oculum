import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:oculum/pages/oculum_dungeon/monster_book.dart';

import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_october27_resources_test.dart' show closeFixture;

const _seahold = 'base_affogato_06';

// The legacy resolver also reads the Italian description. Retain the actual
// pre-edit wording as a fixture so a new phrase cannot silently open a target.
const _formerPoints = [
  'il lato del collo, scoperto quando si volta verso un rumore',
  'le giunture anteriori, meno protette durante uno scatto',
  'la membrana sotto l’arto destro, visibile quando si solleva',
  'il dorso basso, esposto quando si accuccia per difendersi',
  'la sacca luminosa sul fianco, priva di corazza',
  'il piede posteriore sinistro, che cede quando cambia direzione',
  'la placca centrale, più sottile delle altre',
  'le antenne, che perde di vista quando vengono ostacolate',
  'la gola, scoperta nell’istante in cui emette il suo richiamo',
  'la coda alla base, poco protetta e necessaria per l’equilibrio',
];

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

// Text and target selection only. No campaign or real artwork is required.
void _stubArtwork(WidgetTester tester) {
  final png = ByteData.sublistView(
    img.encodePng(img.Image(width: 2, height: 2)),
  );
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == 'AssetManifest.bin') {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      return key.endsWith('.png') || key.endsWith('.webp') ? png : null;
    },
  );
}

void main() {
  test(
    'localized descriptions preserve every basic species Precision target',
    () {
      final species = defaultMonsterBookEntries.where(
        (m) =>
            m.visibleInMonsterBook && RegExp(r'^base_\w+_\d\d$').hasMatch(m.id),
      );
      expect(species, hasLength(77));
      for (final m in species) {
        final former = m.copyWith(
          weakPointIt:
              'Punto debole: ${_formerPoints[int.parse(m.id.split('_').last) - 1]}.',
          weakPointEn: '',
        );
        expect(m.weakPointIt, isNotEmpty, reason: m.id);
        expect(m.weakPointEn, isNotEmpty, reason: m.id);
        expect(
          m.weakPointDescriptionIt,
          isNot(startsWith('Punto debole:')),
          reason: m.id,
        );
        expect(
          m.weakPointDescriptionIt,
          isNot(contains('piede posteriore sinistro')),
          reason: m.id,
        );
        expect(
          m.weakPointDescriptionEn,
          isNot(contains('maintenance joint')),
          reason: m.id,
        );
        expect(
          m.incomingDamageResistancePresets,
          former.incomingDamageResistancePresets,
          reason: m.id,
        );
        expect(
          oculumMonsterHasAnatomicalWeakPoint(m),
          oculumMonsterHasAnatomicalWeakPoint(former),
          reason: m.id,
        );
        for (final exposed in [true, false]) {
          final parts = oculumMonsterPrecisionAnatomy(
            m,
            solarFaceUncovered: exposed,
          );
          final before = oculumMonsterPrecisionAnatomy(
            former,
            solarFaceUncovered: exposed,
          );
          expect(parts, before, reason: m.id);
          for (final discovered in [true, false]) {
            expect(
              oculumMonsterPrecisionChoices(
                parts,
                monster: m,
                weakPointDiscovered: discovered,
              ),
              oculumMonsterPrecisionChoices(
                before,
                monster: former,
                weakPointDiscovered: discovered,
              ),
              reason: m.id,
            );
          }
        }
      }
    },
  );

  test('automatic effects do not turn living creatures into machines', () {
    const former =
        'La giuntura di manutenzione fra le piastre del corpo, scoperta durante il movimento.';
    for (final id in const [
      'weak_horror_lacrimante',
      'weak_horror_ciste',
      'weak_horror_moscerino',
      'weak_horror_portalanterna',
      'weak_horror_mastino',
      'weak_horror_affamato',
      'weak_horror_cucitore',
      'weak_horror_larva',
      'riccio_aculeo',
      // Older campaign sheets can still refer to these hidden entries.
      'weak_horror_sagrestano',
      'weak_horror_mastino_variante_errante',
    ]) {
      final m = oculumSavedMonsterBookEntryById(id)!;
      final previous = m.copyWith(weakPointIt: former);
      expect(
        m.weakPointDescriptionIt,
        isNot(contains('manutenzione')),
        reason: id,
      );
      expect(
        m.weakPointDescriptionEn,
        isNot(contains('maintenance joint')),
        reason: id,
      );
      final parts = oculumMonsterPrecisionAnatomy(m);
      expect(parts, oculumMonsterPrecisionAnatomy(previous), reason: id);
      expect(parts.where((p) => p['weak'] == true).map((p) => p['id']), [
        'body',
        'joint',
      ], reason: id);
      expect(
        m.incomingDamageResistancePresets,
        previous.incomingDamageResistancePresets,
        reason: id,
      );
      // An older per-campaign override may deliberately use the old wording.
      expect(
        MonsterBookEntry.fromJson(previous.toJson()).weakPointDescriptionIt,
        former,
      );
    }
  });

  test(
    'automa and automate still match, automatico and automaticamente do not',
    () {
      final actual = monsterBookEntryById(
        'habitat_postea_automate_infermiere_guasto',
      )!;
      expect(oculumLogicalMonsterWeakPoint(actual), contains('manutenzione'));
      expect(actual.weakPointDescriptionIt, actual.weakPointIt);
      MonsterBookEntry described(String body) => actual.copyWith(
        id: 'check_classification',
        nameIt: 'Creatura di prova',
        descIt: body,
        encounterRules: const {},
        weakPointIt: '',
      );
      for (final body in ['Un automa', 'Due automate']) {
        expect(
          described(body).weakPointDescriptionIt,
          contains('manutenzione'),
        );
      }
      for (final body in ['Effetto automatico', 'Si attiva automaticamente']) {
        expect(
          described(body).weakPointDescriptionIt,
          isNot(contains('manutenzione')),
        );
      }
    },
  );

  test(
    'an imported Master description and custom target remain authoritative',
    () {
      const part = {
        'id': 'owned',
        'label': 'Scelta del Master',
        'weak': true,
        'penalty': 3,
      };
      final saved = monsterBookEntryById(_seahold)!.copyWith(
        weakPointIt: 'Punto debole: testo del Master!',
        weakPointEn: 'A custom weak point.',
        encounterRules: const {
          'precisionBodyParts': [part],
        },
      );
      final imported = MonsterBookEntry.fromJson(saved.toJson());
      expect(imported.weakPointDescriptionIt, saved.weakPointIt);
      expect(imported.weakPointDescriptionEn, saved.weakPointEn);
      expect(oculumMonsterPrecisionAnatomy(imported), [part]);
    },
  );

  testWidgets(
    'Seahold keeps the normal tail and the discovered generic target',
    (tester) async {
      _stubArtwork(tester);
      final (state, p) = await mountFight(tester);
      state.activeCampaignId = 'qa-precisione';
      state.modalitaMaster = false;
      state.sonoCoMaster = false;
      final monster = monsterBookEntryById(_seahold)!;
      expect(monster.weakPointIt, contains('anelli della corazza'));
      expect(monster.weakPointEn, contains('armour rings'));
      await p.showMonsterBookEntry(_seahold);
      await _pump(tester);
      expect(find.byType(AlertDialog), findsNothing);
      p.rememberMonsterDiscovery(_seahold, seen: true);
      final page = p.showMonsterBookEntry(_seahold);
      await _pump(tester);
      expect(find.textContaining('Punto debole: ???'), findsOneWidget);
      expect(find.textContaining(monster.weakPointIt), findsNothing);
      p.rememberMonsterDiscovery(_seahold, seen: true, nameKnown: true);
      await _pump(tester);
      expect(find.textContaining(monster.weakPointIt), findsNothing);
      p.rememberMonsterPage(_seahold);
      await _pump(tester);
      expect(find.text(monster.weakPointIt), findsOneWidget);
      expect(find.textContaining('Punto debole: Punto debole:'), findsNothing);
      expect(find.textContaining('direzione..'), findsNothing);
      Navigator.of(tester.element(find.byType(AlertDialog))).pop();
      await _pump(tester);
      await page;

      final token = <String, dynamic>{
        'id': 'synthetic-seahold',
        'monsterBookId': _seahold,
        'name': 'Seahold',
      };
      final attack = p.selectPrecisionPart(token);
      await _pump(tester);
      expect(find.byType(SimpleDialogOption), findsNWidgets(2));
      expect(find.text('Corpo'), findsOneWidget);
      await tester.tap(find.text('Coda'));
      await _pump(tester);
      expect((await attack)?['id'], 'tail');
      expect(await p.selectPrecisionPart(token, weakOnly: true), {
        'id': 'known',
        'label': 'Punto debole scoperto',
        'penalty': 0,
      });

      state.linguaInglese = true;
      final translated = p.showMonsterBookEntry(_seahold);
      await _pump(tester);
      expect(find.text(monster.weakPointEn), findsOneWidget);
      expect(find.textContaining(monster.weakPointIt), findsNothing);
      state.updateOculumHomeUi(() {
        state.activeCampaignId = 'qa-altra';
      });
      await _pump(tester);
      expect(find.text(monster.weakPointEn), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      await translated;
      await closeFixture(tester, p);
    },
  );
}
