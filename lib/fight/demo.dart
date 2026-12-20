// Isolated UI harness. Never reads or writes campaign data.
import 'dart:async';
import 'package:flutter/material.dart';
import 'stage.dart';
import '../widgets/oculum_encounter_stage.dart';
import 'settings.dart';
import 'motion.dart';
import 'resolution.dart';

const order = [5, 0, 4, 2, 7, 1, 6, 3];
const names = [
  'Seahold',
  'Perlatore',
  'Polpo',
  'Vitribryn',
  'Voragill',
  'Ossivelum',
  'Palloryn',
  'Squaletto',
];
const _life = [64, 77, 68, 72, 78, 67, 80, 74];

List<FightBeat> get sequence {
  int serial = 0;
  FightBeat attack(
    int a,
    int b,
    Strike kind,
    String name,
    int dice,
    int defense, {
    int loss = 0,
    int block = 0,
    int ward = 0,
    bool shatter = false,
    bool crack = false,
    Contact c = Contact.hit,
    String element = '',
    bool crit = false,
  }) => FightBeat(
    id: 'e${serial++}',
    from: '$a',
    to: '$b',
    kind: kind,
    contact: block + ward > 0 && loss == 0 ? Contact.absorbed : c,
    skill: name,
    natural: dice,
    attack: dice + 7,
    defense: defense + 6,
    defenseRoll: defense,
    hp: loss,
    element: element,
    critical: crit,
    wards: [
      if (ward > 0) (purple: true, broken: crack, amount: ward),
      if (block > 0) (purple: false, broken: shatter, amount: block),
    ],
  );
  FightBeat effect(int a, int b, Strike k, String skill, {int healed = 0}) =>
      FightBeat(
        id: 'e${serial++}',
        from: '$a',
        to: '$b',
        kind: k,
        contact: Contact.effect,
        healed: healed,
        skill: skill,
      );
  return [
    attack(
      5,
      0,
      Strike.beam,
      'Raggio di marea',
      15,
      6,
      block: 14,
      element: 'acqua',
    ),
    attack(
      0,
      4,
      Strike.magic,
      'Spire dell’abisso',
      17,
      8,
      ward: 16,
      element: 'ombra',
    ),
    attack(
      4,
      2,
      Strike.blade,
      'Fauci a spirale',
      8,
      16,
      c: Contact.dodge,
      element: 'bestiale',
    ),
    attack(
      2,
      7,
      Strike.volley,
      'Spine di corallo',
      9,
      14,
      c: Contact.parry,
      element: 'perforante',
    ),
    attack(
      7,
      1,
      Strike.open,
      'Anfora infranta',
      19,
      7,
      block: 21,
      element: 'acqua',
      shatter: true,
    ),
    attack(
      1,
      5,
      Strike.bolt,
      'Perla tagliente',
      6,
      15,
      c: Contact.miss,
      element: 'cristallo',
    ),
    attack(
      6,
      0,
      Strike.force,
      'Arco del bronzo',
      18,
      7,
      block: 10,
      element: 'metallo',
      shatter: true,
      loss: 12,
    ),
    effect(3, 0, Strike.heal, 'Linfa delle fronde', healed: 9),
    attack(
      5,
      2,
      Strike.area,
      'Tempesta di sale',
      20,
      4,
      element: 'fulmine',
      loss: 18,
      crit: true,
    ),
    attack(
      0,
      4,
      Strike.beam,
      'Lama di luce',
      16,
      5,
      ward: 11,
      crack: true,
      block: 8,
      shatter: true,
      loss: 6,
      element: 'fulmine',
    ),
    attack(
      4,
      1,
      Strike.bolt,
      'Dardo d’ombra',
      14,
      7,
      loss: 11,
      element: 'ombra',
    ),
    effect(2, 2, Strike.clone, 'Eco del fondale'),
    attack(
      7,
      2,
      Strike.eye,
      'Occhio delle anfore',
      17,
      5,
      loss: 12,
      element: 'acqua',
    ),
    attack(1, 7, Strike.counter, 'Risacca', 12, 3, element: 'acqua', loss: 13),
    effect(6, 6, Strike.boon, 'Canto del bronzo'),
    effect(3, 3, Strike.rebirth, 'Seconda aurora'),
  ];
}

const intro = 1050, interval = 3350;
List<Fighter> cast(List<FightBeat> applied, {bool three = false}) {
  final life = List.of(_life);
  final guard = [24, 21, 0, 0, 8, 0, 0, 0];
  final ward = [0, 0, 0, 0, 27, 0, 0, 0];
  for (final b in applied) {
    final target = int.parse(b.to);
    life[target] += b.healed - b.hp;
    for (final s in b.wards) {
      (s.purple ? ward : guard)[target] -= s.amount;
    }
  }
  return [
    for (final i in order)
      Fighter(
        id: '$i',
        name: names[i],
        team: three && i == 6
            ? 'N'
            : three && (i == 1 || i == 4)
            ? 'C'
            : i < 4
            ? 'A'
            : 'B',
        teamName: three && i == 6
            ? 'Neutrali'
            : three && (i == 1 || i == 4)
            ? 'Perle'
            : i < 4
            ? 'Fronde'
            : 'Abisso',
        neutral: three && i == 6,
        color: three && i == 6
            ? const Color(0xffddebf1)
            : three && (i == 1 || i == 4)
            ? gold
            : i < 4
            ? mint
            : coral,
        portrait: AssetImage('assets/fight/eiva_$i.webp'),
        art: i == 7 ? const AssetImage('assets/fight/squaletto.webp') : null,
        hp: life[i],
        maxHp: _life[i],
        shield: guard[i],
        oculum: ward[i],
      ),
    if (applied.any((b) => b.kind == Strike.clone))
      const Fighter(
        id: 'clone',
        name: 'Eco',
        team: 'A',
        teamName: 'Fronde',
        color: mint,
        portrait: AssetImage('assets/fight/eiva_2.webp'),
        condition: 'Clone',
        canAct: false,
      ),
  ];
}

class Rehearsal extends StatelessWidget {
  const Rehearsal({
    super.key,
    required this.script,
    required this.step,
    required this.landed,
    this.three = false,
    this.viewAs = 'A',
    this.onCue,
    this.actions,
  });
  final List<FightBeat> script;
  final int step;
  final bool landed, three;
  final String? viewAs;
  final ValueChanged<String>? onCue;
  final Widget? actions;
  @override
  Widget build(BuildContext context) {
    final n = step.clamp(0, script.length - 1);
    if (Uri.base.queryParameters['mode'] == 'original') {
      final actors = cast(
        script.take(n + (landed && step >= 0 ? 1 : 0)).toList(),
        three: three,
      );
      return Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: OculumEncounterStage(
                  tokens: [
                    for (final a in actors)
                      {'id': a.id, 'name': a.name, 'hp': a.hp, 'team': a.team},
                  ],
                  activeIndex: actors.indexWhere((a) => a.id == script[n].from),
                  portraitBuilder: (token) => Image.asset(
                    'assets/fight/eiva_${token["id"] == "clone" ? 2 : token["id"]}.webp',
                    fit: BoxFit.cover,
                  ),
                  accent: mint,
                  events: step >= 0 ? [script[n].result] : const [],
                ),
              ),
            ),
          ),
          ?actions,
        ],
      );
    }
    return EivaStage(
      title: 'La chiusa di Eiva',
      demo: true,
      viewerTeam: viewAs,
      onCue: onCue,
      actors: cast(
        script.take(n + (landed && step >= 0 ? 1 : 0)).toList(),
        three: three,
      ),
      active: script[n].from,
      round: 3 + n ~/ 8,
      events: script.take(step + 1).toList(),
      backdrop: const AssetImage('assets/fight/eiva.webp'),
      monster: const AssetImage('assets/fight/squaletto.webp'),
      actions: actions,
      onTap: (actor) => showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(actor.name),
          content: Text(
            '${actor.teamName}   ·   ${actor.hp ?? "—"} PV\nScudo ${actor.shield ?? 0}   ·   Oculum ${actor.oculum ?? 0}\n${actor.condition}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await fightSettings.load();
  final mode = Uri.base.queryParameters['mode'];
  if (mode != null) {
    fightSettings.flame = mode != 'flutter';
    fightSettings.detail =
        Detail.values.where((d) => d.name == mode).firstOrNull ?? Detail.full;
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const _Lab(),
    ),
  );
}

class _Lab extends StatefulWidget {
  const _Lab();
  @override
  State<_Lab> createState() => _LabState();
}

class _LabState extends State<_Lab> {
  int step = -1, run = 0;
  bool playing = false, landed = false, three = false;
  Timer? timer, hit;
  List<FightBeat> script = sequence;
  void next() {
    timer?.cancel();
    hit?.cancel();
    setState(() {
      if (++step == script.length) {
        step = 0;
        run++;
        script = sequence
            .map(
              (b) => FightBeat(
                id: '$run-${b.id}',
                from: b.from,
                to: b.to,
                kind: b.kind,
                skill: b.skill,
                contact: b.contact,
                hp: b.hp,
                healed: b.healed,
                attack: b.attack,
                defense: b.defense,
                natural: b.natural,
                defenseRoll: b.defenseRoll,
                element: b.element,
                critical: b.critical,
                wards: b.wards,
              ),
            )
            .toList();
      }
      landed = !fightSettings.motion || MediaQuery.disableAnimationsOf(context);
    });
    final b = script[step];
    hit = Timer(
      Duration(
        milliseconds: ((b.impact + 440 * b.wards.length) / fightSettings.speed)
            .round(),
      ),
      () => setState(() => landed = true),
    );
    if (playing) timer = Timer(const Duration(milliseconds: interval), next);
  }

  @override
  void dispose() {
    timer?.cancel();
    hit?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Rehearsal(
      script: script,
      step: step,
      landed: landed,
      three: three,
      actions: Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton.icon(
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            label: Text(playing ? 'Ferma sequenza' : 'Avvia prova'),
            onPressed: () {
              setState(() => playing = !playing);
              if (playing) {
                next();
              } else {
                timer?.cancel();
              }
            },
          ),
          IconButton(
            tooltip: 'Prossima azione',
            onPressed: next,
            icon: const Icon(Icons.skip_next),
          ),
          FilterChip(
            label: const Text('Tre squadre'),
            selected: three,
            onSelected: (v) => setState(() => three = v),
          ),
        ],
      ),
    ),
  );
}
