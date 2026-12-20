import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'oculum_theme_effects_portrait_test.dart' as fixtures;

void _stubArtwork(WidgetTester tester) {
  // This fixture only checks interaction. The artwork lives in the asset bundle.
  final png = img.encodePng(img.Image(width: 2, height: 2));
  tester.binding.defaultBinaryMessenger.setMockMessageHandler(
    'flutter/assets',
    (message) async {
      final key = utf8.decode(
        message!.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key == "AssetManifest.bin") {
        return const StandardMessageCodec().encodeMessage(<String, dynamic>{});
      }
      if (const ['.png', '.webp', '.jpg'].any(key.endsWith)) {
        return ByteData.sublistView(png);
      }
      return null;
    },
  );
}

OculumTitle _title({bool evolved = false}) => OculumTitle.fromJson({
  'nome': 'Custode dei venti',
  'tipo': 'Titolo Azione',
  'evoluto': evolved,
  'skill': 'Riparo',
  'skillCooldown': {'amount': 5, 'remaining': 3, 'encounterKey': 'prova'},
  'skillCost': {'resource': 'materia', 'amountExpression': '2'},
  'skillEffects': [
    {
      'id': 'cura_1',
      'type': 'cura',
      'valueExpression': '5',
      'recipient': 'alleato',
      'minimumTargets': 1,
      'maximumTargets': 3,
      'mode': 'rigenerazione',
      'duration': '2',
      'durationUnit': 'turni',
    },
  ],
  'pergamena': {'origine': 'Archivio'},
  if (evolved) ...{
    'openSkill': 'Proteggi',
    'openName': 'Baluardo',
    'openDescription': 'Difendi la soglia',
    'openBuff': '@Scudo+3',
    'openLifecycle': {'turns': 2},
    'openUsedSinceLongRest': true,
    'openEffects': [
      {'id': 'barriera', 'type': 'scudo', 'valueExpression': '3'},
    ],
    'openExtra': [
      {
        'nome': 'Aurora',
        'openSkill': 'Luce',
        'runa': 17,
        'openEffects': [
          {'id': 'aurora', 'type': 'scudo', 'valueExpression': '9'},
        ],
      },
    ],
  },
});

OculumTitle _reload(OculumTitle title) => OculumTitle.fromJson(
  jsonDecode(jsonEncode(title.toJson())) as Map<String, dynamic>,
);

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 380));
}

Future<void> _show(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _pump(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder);
  await _pump(tester);
}

Finder _key(String name) => find.byKey(ValueKey(name));

Future<void> _mount(WidgetTester tester, Size size, OculumTitle title) async {
  _stubArtwork(tester);
  final dynamic state = await fixtures.mountSheet(tester, size);
  state.updateOculumHomeUi(() {
    state.titoli
      ..clear()
      ..add(title);
    state.paginaCorrente = 2;
  });
  await _pump(tester);
  final finder = find.text('[${title.nome}]');
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      400,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await _tap(tester, finder);
}

Future<void> _save(WidgetTester tester) async {
  await _tap(tester, _key('title_skill_save'));
  // Keep the synthetic sheet in memory between actions.
  OculumPerformanceProbe(
    tester.state(find.byType(OculumHomePage)),
  ).cancelPendingSave();
}

void main() {
  test(
    'Old titles retain unknown fields and leave Open skills unconfigured',
    () {
      final title = _reload(_title(evolved: true));
      expect(title.openSkillConfig, isNull);
      expect(title.toJson(), isNot(contains('openSkillConfig')));
      expect(
        title.openExtra.single.toJson(),
        isNot(contains('openSkillConfig')),
      );
      expect(title.toJson()['pergamena'], {'origine': 'Archivio'});
      expect(title.openExtra.single.toJson()['runa'], 17);
      expect(title.openExtra.single.effects.single.id, 'aurora');
      title.openSkillConfig = TitleExtraSkillEntry.fromJson({
        'nome': 'Ricordo',
        'testoAntico': 'Incisione',
        'combatRole': 'supporto',
        'cost': {'resource': 'oculum', 'amountExpression': '4'},
      });
      final updated = _reload(title);
      expect(updated.openSkillConfig!.toJson()['testoAntico'], 'Incisione');
      updated.openSkillConfig!.cost = null;
      expect(_reload(updated).openSkillConfig!.cost, isNull);
    },
  );
  testWidgets('No Open needed for Title Skills', (tester) async {
    final title = _title();
    await _mount(tester, const Size(390, 844), title);
    expect(_key('title_skill_edit_open'), findsNothing);
    await _tap(tester, _key('title_skill_edit_add'));
    await _tap(tester, find.text('Annulla').last);
    expect(title.skillExtra, isEmpty);
    await _tap(tester, _key('title_skill_edit_add'));
    await _tap(tester, _key('title_skill_role_difesa'));
    await _save(tester);
    expect(title.skillExtra.single.combatRole, 'difesa');
    expect(title.evoluto, isFalse);
    expect(title.openExperienceClaimed, 0);
    await _tap(tester, _key('title_skill_edit_base_0'));
    await _tap(tester, find.text('Cooldown strutturato'));
    final cooldown = find.descendant(
      of: _key('cooldown_amount_title_skill_draft'),
      matching: find.byType(TextField),
    );
    await _show(tester, cooldown);
    await tester.enterText(cooldown, '6');
    await _pump(tester);
    await _save(tester);
    expect(_reload(title).skillExtra.single.cooldown!.amount, 6);
    expect(title.evoluto, isFalse);
    expect(title.openSkillConfig, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Save and cancel affect only the selected Title or Open Skill', (
    tester,
  ) async {
    final title = _title(evolved: true);
    await _mount(tester, const Size(1360, 960), title);
    final old = title.toJson();
    await _tap(tester, _key('title_skill_edit_base'));
    await _tap(tester, _key('title_skill_role_attacco'));
    await _tap(tester, find.text('Cooldown strutturato'));
    final cooldown = find.descendant(
      of: _key('cooldown_amount_title_skill_draft'),
      matching: find.byType(TextField),
    );
    await _show(tester, cooldown);
    await tester.enterText(cooldown, '8');
    await _pump(tester);
    await _tap(tester, find.text('Annulla').last);
    expect(title.toJson(), old);
    await _tap(tester, _key('title_skill_edit_open'));
    expect(
      tester.widget<FilledButton>(_key('title_skill_save')).onPressed,
      isNull,
    );
    await _tap(tester, _key('title_skill_role_supporto'));
    final name = find.descendant(
      of: _key('title_skill_name'),
      matching: find.byType(TextField),
    );
    final desc = find.descendant(
      of: _key('title_skill_description'),
      matching: find.byType(TextField),
    );
    await tester.enterText(name, 'Vento');
    await tester.enterText(desc, 'Vento protettivo');
    await _pump(tester);
    await _save(tester);
    final stored = _reload(title);
    expect(stored.openSkillConfig!.nome, 'Vento');
    expect(stored.openSkillConfig!.combatRole, 'supporto');
    expect(stored.openSkill, 'Vento protettivo');
    expect(stored.openSkillConfig!.descrizione, stored.openSkill);
    expect(stored.openExtra.single.openSkillConfig, isNull);
    expect(stored.openUsedSinceLongRest, isTrue);
    expect(stored.openAttiva, isFalse);
    expect(stored.openEffects.single.id, 'barriera');
    await _tap(tester, _key('title_skill_edit_open'));
    expect(tester.widget<TextField>(name).controller!.text, 'Vento');
    expect(tester.widget<TextField>(desc).controller!.text, 'Vento protettivo');
    expect(
      tester.widget<ChoiceChip>(_key('title_skill_role_supporto')).selected,
      isTrue,
    );
    await _tap(tester, find.text('Annulla').last);
    await _tap(tester, _key('title_skill_edit_open_0'));
    await _tap(tester, _key('title_skill_role_attacco'));
    await _save(tester);
    expect(
      _reload(title).openExtra.single.openSkillConfig!.combatRole,
      'attacco',
    );
    await _tap(tester, _key('title_skill_edit_activation_0'));
    expect(find.text('Cooldown strutturato'), findsNothing);
    await _tap(tester, _key('title_skill_role_difesa'));
    await _save(tester);
    expect(_reload(title).openExtra.single.combatRole, 'difesa');
    expect(title.openExtra.single.openSkillConfig!.combatRole, 'attacco');
    expect(title.openExtra.single.effects.single.id, 'aurora');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Edit a structured effect and a cost on a phone', (tester) async {
    final title = _title();
    await _mount(tester, const Size(390, 844), title);
    await _tap(tester, _key('title_skill_edit_base'));
    final costValue = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.labelText == 'Valore/formula del costo',
    );
    await _tap(tester, find.text('Costo strutturato opzionale'));
    final custom = find.descendant(
      of: _key('custom_cost_title_skill_draft'),
      matching: find.byType(TextField),
    );
    await _show(tester, custom);
    await tester.enterText(custom, 'item:');
    await _pump(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(
      tester.widget<FilledButton>(_key('title_skill_save')).onPressed,
      isNull,
    );
    tester.testTextInput.enterText('item:Polvere');
    await _pump(tester);
    await _show(tester, costValue);
    await tester.enterText(costValue, '7');
    await _pump(tester);
    await _tap(tester, find.text('Impostazioni avanzate · effetti'));
    await _tap(tester, find.text('Cura / rigenerazione').last);
    final duration = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == 'Durata',
    );
    await _show(tester, duration);
    await tester.enterText(duration, '4');
    final maximum = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.labelText?.startsWith('Bersagli / colpi massimi') ??
              false),
    );
    await _show(tester, maximum);
    await tester.enterText(maximum, '5');
    await _pump(tester);
    await _tap(tester, find.text('Salva effetto'));
    await _pump(tester);
    expect(title.skillEffects.single.maximumTargets, 3);
    expect(title.skillCost!.amountExpression, '2');
    // Simulate an actual turn while the player is still editing the cost.
    title.skillCooldown!.tick('turni');
    await _save(tester);
    final saved = _reload(title);
    expect(saved.skillEffects.single.maximumTargets, 5);
    expect(saved.skillEffects.single.duration, '4');
    expect(saved.skillEffects.single.id, 'cura_1');
    expect(saved.skillCooldown!.remaining, 2);
    expect(saved.skillCooldown!.encounterKey, 'prova');
    expect(saved.skillCost!.resource, 'item:Polvere');
    expect(saved.skillCost!.amountExpression, '7');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
