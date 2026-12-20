import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oculum/main.dart';
import 'package:oculum/widgets/oculum_attack_planner.dart';
import 'oculum_escape_provoker_test.dart' show mountFight;
import 'oculum_theme_effects_portrait_test.dart' show mountSheet;
import 'oculum_october27_resources_test.dart' show closeFixture;
import 'support/fight_three/scenario.dart' show FixedDie;

OculumTitle _title({bool evolved = false}) => OculumTitle(
  nome: 'Scudo vigile',
  tipo: 'Standard',
  ottenimento: '',
  buff: '',
  puntoCieco: '',
  richiede: '',
  skill: '',
  evoluto: evolved,
  equipaggiato: true,
);

TitleExtraSkillEntry _skill(String name, {int? cost}) => TitleExtraSkillEntry(
  nome: name,
  descrizione: 'Protegge chi la usa.',
  combatRole: 'difesa',
  cost: cost == null ? null : OculumSkillCost(amountExpression: '$cost'),
  cooldown: OculumAbilityCooldown(amount: 2),
  effects: [
    OculumStructuredEffect(type: 'difesa', valueExpression: '7', duration: '2'),
  ],
);

Future<void> _pump(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> _click(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.tap(button);
  await _pump(tester);
}

Future<void> _panel(
  WidgetTester tester,
  OculumPerformanceProbe probe,
  String match, {
  bool use = true,
  bool visible = true,
  OculumCombatAbilityRole role = OculumCombatAbilityRole.defense,
}) async {
  final opening = probe.openCombatActionPanel(role);
  await _pump(tester);
  final option = find.descendant(
    of: find.byType(AlertDialog).last,
    matching: find.textContaining(match),
  );
  expect(option, visible ? findsOneWidget : findsNothing);
  await _click(tester, visible && use ? option : find.text('Chiudi').last);
  await opening;
  await _pump(tester);
}

Future<(dynamic, OculumPerformanceProbe)> _mount(WidgetTester tester) async {
  final dynamic state = await mountSheet(tester, const Size(1440, 1000));
  state.datiCaricati = false;
  state.oculumController.text = '20';
  state.currentOculumController.text = '10';
  final p = OculumPerformanceProbe(state)..invalidateDerivedCaches();
  return (state, p);
}

void main() {
  testWidgets(
    'Titolo senza Open, Skill extra gratuita distinta dalla primaria costosa',
    (tester) async {
      final (state, p) = await _mount(tester);
      final extra = _skill('Presa salda');
      final title = _title()
        ..skill = 'Colpo'
        ..skillCost = OculumSkillCost(amountExpression: '9000')
        ..skillExtra.add(extra);
      state.titoli.add(title);
      await _panel(tester, p, 'Presa salda');
      if (find.widgetWithText(FilledButton, 'Conferma').evaluate().isNotEmpty) {
        await _click(
          tester,
          find.widgetWithText(FilledButton, 'Conferma').last,
        );
      }
      expect(p.activeEffectBonus('difesa'), 7);
      expect(title.evoluto, false);
      expect(title.openAttiva, false);
      expect(extra.cooldown!.remaining, 2);
      expect(state.currentOculumController.text, '10');
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'La Skill Open usa il proprio costo e CD anche a Open spenta, mai durante l’attivazione',
    (tester) async {
      final (state, p) = await _mount(tester);
      final extra = _skill('Parata ramata', cost: 3);
      final title = _title(evolved: true)
        ..openName = 'Forgia'
        ..openSkillConfig = extra
        ..openSkill = extra.descrizione;
      state.titoli.add(title);
      await _panel(tester, p, 'Parata ramata');
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(state.currentOculumController.text, '7');
      expect(extra.cooldown!.remaining, 2);
      expect(title.openAttiva, false);
      expect(p.activeEffectBonus('difesa'), 7);
      p.useTitleOpen(title);
      expect(title.openAttiva, true);
      expect(p.activeEffectBonus('difesa'), 7);
      expect(state.currentOculumController.text, '7');
      await _panel(tester, p, 'Parata ramata', visible: false);
      p.tickEquipmentCooldowns();
      expect(extra.cooldown!.remaining, 1);
      p.tickEquipmentCooldowns();
      await _panel(tester, p, 'Parata ramata', use: false);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Una Open aggiuntiva conserva disponibilità con altra Open e si ferma se la config cambia prima della conferma',
    (tester) async {
      final (state, p) = await _mount(tester);
      final skill = _skill('Presidio remoto', cost: 4);
      final other = TitleOpenEntry(nome: 'Sorgente', openSkillConfig: skill);
      final title = _title(evolved: true)
        ..openName = 'Sabbia'
        ..openExtra.add(other);
      state.titoli.add(title);
      p.useTitleOpen(title);
      expect(title.openAttiva, true);
      await _panel(tester, p, 'Presidio remoto');
      other.openSkillConfig = null;
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(skill.cooldown!.remaining, 0);
      expect(state.currentOculumController.text, '10');
      expect(p.activeEffectBonus('difesa'), 0);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'I costi aggiuntivi e le condizioni non risolte bloccano anche la barra reale',
    (tester) async {
      final (state, p) = await _mount(tester);
      final skill = _skill('Argine cieco', cost: 1);
      skill.cost!.additionalCosts.add(
        OculumSkillCost(resource: 'volonta', amountExpression: '999'),
      );
      final title = _title()..skillExtra.add(skill);
      state.titoli.add(title);
      await _panel(tester, p, 'Argine cieco', visible: false);
      skill.cost!.additionalCosts.clear();
      skill.descrizione = '[Richiede: luna blu] Difesa +7';
      await _panel(tester, p, 'Argine cieco', visible: false);
      skill.descrizione = 'Difesa +7';
      await _panel(tester, p, 'Argine cieco', use: false);
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Attacco della Skill Open in Fight porta al planner multibersaglio una sola volta',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.currentOculumController.text = '10';
      state.oculumController.text = '20';
      p.invalidateDerivedCaches();
      final config = _skill('Schegge gemelle', cost: 2)
        ..combatRole = 'attacco'
        ..effects = [
          OculumStructuredEffect(
            type: 'danno',
            recipient: 'nemico',
            valueExpression: '5',
            minimumTargets: 2,
            maximumTargets: 3,
          ),
        ];
      final title = _title(evolved: true)
        ..openName = 'Varco'
        ..openSkillConfig = config;
      state.titoli.add(title);
      await _panel(
        tester,
        p,
        'Schegge gemelle',
        role: OculumCombatAbilityRole.attack,
      );
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      final planner = find.byType(OculumAttackPlanner);
      expect(planner, findsOneWidget);
      expect(tester.widget<OculumAttackPlanner>(planner).minimumTargets, 2);
      expect(tester.widget<OculumAttackPlanner>(planner).maximumTargets, 3);
      expect(state.currentOculumController.text, '8');
      expect(config.cooldown!.remaining, 2);
      Navigator.of(tester.element(planner)).pop();
      await _pump(tester);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Utilità della Open extra consegna solo gli effetti di quella Skill',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.currentOculumController.text = '10';
      state.oculumController.text = '20';
      state.activeStructuredEffects.add(<String, dynamic>{
        'source': 'Protezione precedente',
        'mode': 'prossima_azione',
        'unit': 'azioni',
        'remaining': 1,
        'type': 'pending_target',
        'effectId': 'other',
        'effect': OculumStructuredEffect(
          id: 'other',
          type: 'scudo',
          recipient: 'alleato',
          valueExpression: '53',
        ).toJson(),
      });
      final before = readIntValue(state.scudoController.text);
      p.invalidateDerivedCaches();
      final config = _skill('Soccorso fedele', cost: 1)
        ..combatRole = 'supporto'
        ..effects = [
          OculumStructuredEffect(
            type: 'scudo',
            recipient: 'alleato',
            valueExpression: '11',
            minimumTargets: 1,
            maximumTargets: 2,
          ),
        ];
      final title = _title(evolved: true)
        ..openExtra.add(TitleOpenEntry(nome: 'Fede', openSkillConfig: config));
      state.titoli.add(title);
      await _panel(
        tester,
        p,
        'Soccorso fedele',
        role: OculumCombatAbilityRole.support,
      );
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(find.text('Supporto · scegli i destinatari'), findsOneWidget);
      expect(find.textContaining('da 1 a 2'), findsOneWidget);
      await _click(tester, find.byTooltip('Aggiungi destinatario').first);
      await _click(
        tester,
        find.widgetWithText(FilledButton, 'Applica supporto').last,
      );
      expect(state.currentOculumController.text, '9');
      expect(readIntValue(state.scudoController.text), before + 11);
      expect(
        (state.activeStructuredEffects as List).any(
          (e) => e['source'] == 'Protezione precedente',
        ),
        true,
      );
      expect(config.cooldown!.remaining, 2);
      p.tickEquipmentCooldowns();
      expect(
        (state.titoli.last as OculumTitle)
            .openExtra
            .single
            .openSkillConfig!
            .cooldown!
            .remaining,
        1,
      );
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'La forma utile non sblocca un attacco sopra livello; il selettore filtra il ruolo',
    (tester) async {
      final (state, p) = await _mount(tester);
      state.livelloController.text = '2';
      final skill = CharacterSkill(
        nome: 'Doppio sentiero',
        tipo: 'Attiva',
        costo: '',
        cooldown: '',
        descrizione: '',
        equipaggiata: true,
        forme: [
          CharacterSkillForm(
            nome: 'I',
            livello: '0',
            tipo: 'Difesa',
            descrizione: 'Parata presente',
            effettiStrutturati: [
              OculumStructuredEffect(type: 'difesa', valueExpression: '11'),
            ],
          ),
          CharacterSkillForm(
            nome: 'II',
            livello: '7',
            tipo: 'Attacco',
            descrizione: 'Attacco futuro',
            effettiStrutturati: [
              OculumStructuredEffect(
                type: 'danno',
                recipient: 'nemico',
                valueExpression: '7',
              ),
            ],
          ),
        ],
      );
      state.skills.add(skill);
      await _panel(
        tester,
        p,
        'Doppio sentiero',
        visible: false,
        role: OculumCombatAbilityRole.attack,
      );
      state.livelloController.text = '10';
      await _panel(
        tester,
        p,
        'Doppio sentiero',
        role: OculumCombatAbilityRole.attack,
      );
      expect(find.textContaining('Attacco futuro'), findsOneWidget);
      expect(find.textContaining('Parata presente'), findsNothing);
      Navigator.of(tester.element(find.byType(SimpleDialog))).pop();
      await _pump(tester);
      await closeFixture(tester, p);
    },
  );
  testWidgets(
    'Skill Open di Art staccata o bloccata dal livello rimane invisibile',
    (tester) async {
      final (state, p) = await _mount(tester);
      state.livelloController.text = '2';
      final art = CharacterArt(
        nome: 'Venti',
        tipo: 'Art',
        descrizione: '',
        skills: [
          for (final n in ['sud', 'est', 'nord'])
            ArtSkill(nome: n, evo3: 'Forma terza $n'),
        ],
        openName: 'Maestrale',
        openDescription: 'Protezione dal vento',
        openSkill: 'Richiede livello 5.',
        openSkillType: 'attacco',
        openSkillEffects: [
          OculumStructuredEffect(
            type: 'danno',
            recipient: 'nemico',
            valueExpression: '5',
          ),
        ],
        hasIntegrity: false,
        incorporata: true,
      );
      state.arti.add(art);
      await _panel(
        tester,
        p,
        'Maestrale · Skill Open',
        visible: false,
        role: OculumCombatAbilityRole.attack,
      );
      art.incorporata = false;
      await _panel(
        tester,
        p,
        'Maestrale · Skill Open',
        visible: false,
        role: OculumCombatAbilityRole.attack,
      );
      state.livelloController.text = '6';
      await _panel(
        tester,
        p,
        'Maestrale · Skill Open',
        use: false,
        role: OculumCombatAbilityRole.attack,
      );
      await closeFixture(tester, p);
    },
  );

  testWidgets(
    'Potenziamento vincolato alla propria Open senza alterare la formula salvata',
    (tester) async {
      final (state, p) = await _mount(tester);
      final config = _skill('Luce su bronzo');
      config.effects.single.valueExpression = '4 + monster_open_bonus';
      final other = _title(evolved: true)
        ..nome = 'Nube'
        ..openName = 'Nebbia';
      final title = _title(evolved: true)
        ..openName = 'Bronzo'
        ..openSkillConfig = config;
      state.titoli.addAll([other, title]);
      p.useTitleOpen(other);
      other.openLifecycle['skillBonus'] = 99;
      await _panel(tester, p, 'Luce su bronzo');
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(p.activeEffectBonus('difesa'), 4);
      expect(config.effects.single.valueExpression, '4 + monster_open_bonus');
      p.tickEquipmentCooldowns();
      p.tickEquipmentCooldowns();
      state.activeStructuredEffects.clear();
      p.useTitleOpen(title);
      title.openLifecycle['skillBonus'] = 9;
      await _panel(tester, p, 'Luce su bronzo');
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(p.activeEffectBonus('difesa'), 13);
      expect(config.effects.single.valueExpression, '4 + monster_open_bonus');
      await closeFixture(tester, p);
    },
  );

  void protectionTest(int natural) => testWidgets(
    natural == 1
        ? 'La protezione di Titolo con critico negativo lascia la scelta sulla seconda difesa'
        : 'La protezione di Titolo prepara la difesa contro una richiesta senza risolverla da sola',
    (tester) async {
      final (state, p) = await mountFight(tester);
      state.currentOculumController.text = '10';
      state.oculumController.text = '20';
      state.masterInitiativeActiveIndex = 1;
      p.recordCurrentEncounter();
      state.masterInitiativeGroups.first['fightStarted'] = true;
      final req = <String, dynamic>{
        'id': 'blk',
        'scope': p.permissionScope,
        'encounterId': 'encounter_1',
        'status': 'pending',
        'sourceTag': 'ENEMY',
        'sourceName': 'Avversario',
        'targetTag': p.ownerTag(),
        'attack': 1,
        'damage': 1,
        'natural': 1,
        'choice': 'vc',
        'level': 0,
        'grade': 0,
        'element': 'fisico',
        'difficulty': 'normale',
      };
      state.onlineCombatRequests[req['id']] = req;
      final title = _title()..skillExtra.add(_skill('Presa salda', cost: 2));
      state.titoli.add(title);
      p.invalidateDerivedCaches();
      await _panel(tester, p, 'Presa salda');
      await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
      expect(req['status'], 'pending');
      expect(p.activeEffectBonus('difesa'), 7);
      expect(state.currentOculumController.text, '8');
      expect(state.masterInitiativeActiveIndex, 1);
      // A natural 1 legitimately leaves a failed first defense open for a retry.
      p.setSheetRollRandom(natural: FixedDie(natural));
      await tester.runAsync(() => p.defendCombat(req, 'cm'));
      if (natural == 1) {
        expect(req['status'], 'pending');
        expect(req['firstDefenseNatural'], 1);
        expect(req['firstDefenseChoice'], 'cm');
        expect(req['firstDefense'], lessThan(req['attack'] as int));
        expect(req['damageReceipt'], isNull);
      } else {
        expect(req['status'], 'resolved');
        expect(req['defenseNatural'], natural);
        expect(req['outcome'], 'avoided');
      }
      expect(state.currentOculumController.text, '8');
      expect(state.masterInitiativeActiveIndex, 1);
      await closeFixture(tester, p);
    },
  );

  protectionTest(10);
  protectionTest(1);

  testWidgets(
    'La sola attivazione offensiva di una Open passa i suoi limiti al planner',
    (tester) async {
      final (state, p) = await mountFight(tester);
      final config = _skill('Presa salda', cost: 2);
      final title = _title(evolved: true)
        ..openName = 'Fiamme gemelle'
        ..openCombatRole = 'attacco'
        ..openEffects = [
          OculumStructuredEffect(
            type: 'danno',
            recipient: 'nemico',
            valueExpression: '5',
            minimumTargets: 2,
            maximumTargets: 2,
          ),
        ]
        ..openSkillConfig = config;
      state.titoli.add(title);
      await _panel(
        tester,
        p,
        'Apri Fiamme gemelle',
        role: OculumCombatAbilityRole.attack,
      );
      expect(title.openAttiva, isTrue);
      expect(config.cooldown!.remaining, 0);
      expect(p.activeEffectBonus('difesa'), 0);
      final planner = find.byType(OculumAttackPlanner);
      expect(planner, findsOneWidget);
      expect(tester.widget<OculumAttackPlanner>(planner).minimumTargets, 2);
      expect(tester.widget<OculumAttackPlanner>(planner).maximumTargets, 2);
      Navigator.of(tester.element(planner)).pop();
      await _pump(tester);
      await closeFixture(tester, p);
    },
  );
  testWidgets('Un costo espresso in Azioni non viene sottratto agli Oculum', (
    tester,
  ) async {
    final (state, p) = await _mount(tester);
    final skill = _skill('Parata pronta')
      ..descrizione = 'Costo: 1 Azione. Protegge chi la usa.';
    state.titoli.add(_title()..skillExtra.add(skill));
    await _panel(tester, p, 'Parata pronta');
    await _click(tester, find.widgetWithText(FilledButton, 'Conferma').last);
    expect(state.currentOculumController.text, '10');
    expect(skill.cooldown!.remaining, 2);
    await closeFixture(tester, p);
  });

  test(
    'Il costo in Reazioni non sostituisce una spesa esplicita di risorsa',
    () {
      expect(oculumParseAbilityCost('Costo: 1 Reazione veloce.'), isNull);
      expect(oculumParseAbilityCost('Costo: 1 Azione + 2 Volontà.'), (
        minimum: 2,
        maximum: 2,
        resource: 'volonta',
      ));
      expect(oculumParseAbilityCost('Costo: 1 Reazione. Costo: 2/4 Oculum.'), (
        minimum: 2,
        maximum: 4,
        resource: 'oculum',
      ));
    },
  );
}
