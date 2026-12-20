// Opt-in visual QA. The sequence and health counters are independent from
// all campaigns. Only the renderer and audio playback are shared.
import 'dart:async';
import 'package:flutter/material.dart';
import 'motion.dart';
import 'stage.dart';
import 'resolution.dart';

const elementalOrder = [
  'cura',
  'fuoco',
  'acqua',
  'fulmine',
  'gelo',
  'vento',
  'terra',
  'lava',
  'nuvola',
  'roccia',
  'fango',
  'cenere',
  'natura',
  'pianta',
  'radice',
  'veleno',
  'acido',
  'sangue',
  'osso',
  'corrotto',
  'nonmorto',
  'necrotico',
  'bestiale',
  'slime',
  'taglio',
  'perforante',
  'contundente',
  'fisico',
  'metallo',
  'postea',
  'cristallo',
  'tecnologia',
  'laser',
  'proiettile',
  'esplosivo',
  'radiazione',
  'plasma',
  'sonoro',
  'vapium',
  'oculum',
  'stella',
  'lunare',
  'solare',
  'tempo',
  'spazio',
  'gravita',
  'vuoto',
  'sogno',
  'caos',
  'psichico',
  'magia',
  'energia',
  'spirituale',
  'demoniaco',
  'diabolico',
  'oscuro',
  'sacro',
  'angelico',
  'maledizione',
  'benedizione',
  'vero',
  'sconosciuto',
  'cura',
];
const atlasIntro = 650, atlasInterval = 2100;
String elementTitle(String id) => switch (id) {
  'gravita' => 'Gravità',
  'caos' => 'Chaos',
  'nonmorto' => 'Non morto',
  _ => id[0].toUpperCase() + id.substring(1),
};
List<FightBeat> atlasScript() => [
  for (final (i, id) in elementalOrder.indexed)
    FightBeat(
      id: 'element-$i',
      element: id,
      from: '5',
      to: '7',
      kind: switch (id) {
        'cura' => Strike.heal,
        'taglio' || 'fisico' || 'bestiale' => Strike.blade,
        'contundente' || 'terra' || 'roccia' => Strike.force,
        'laser' || 'energia' || 'fulmine' || 'oculum' => Strike.beam,
        'esplosivo' || 'radiazione' || 'sonoro' => Strike.area,
        'proiettile' || 'perforante' || 'cristallo' => Strike.bolt,
        _ => Strike.magic,
      },
      skill: elementTitle(id),
      contact: id == 'cura' ? Contact.effect : Contact.hit,
      hp: id == 'cura' ? 0 : 2,
      healed: id == 'cura' ? 24 : 0,
    ),
];

class AtlasFrame extends StatelessWidget {
  const AtlasFrame({
    super.key,
    required this.script,
    required this.step,
    required this.landed,
    this.onCue,
    this.actions,
  });
  final List<FightBeat> script;
  final int step;
  final bool landed;
  final ValueChanged<String>? onCue;
  final Widget? actions;
  @override
  Widget build(BuildContext context) {
    final n = step.clamp(0, script.length - 1);
    final hp = script
        .take(step + (landed ? 1 : 0) < 0 ? 0 : step + (landed ? 1 : 0))
        .fold(156, (v, b) => v + b.healed - b.hp);
    return EivaStage(
      title: 'Atlante degli elementi',
      demo: true,
      onCue: onCue,
      onTap: (_) {},
      actors: [
        const Fighter(
          id: '5',
          name: 'Ossivelum',
          team: 'A',
          teamName: 'Abisso',
          color: coral,
          portrait: AssetImage('assets/fight/eiva_5.webp'),
        ),
        Fighter(
          id: '7',
          name: 'Squaletto',
          team: 'B',
          teamName: 'Fronde',
          color: mint,
          hp: hp,
          maxHp: 180,
          portrait: const AssetImage('assets/fight/squaletto.webp'),
          crop: Alignment.centerLeft,
        ),
      ],
      active: '5',
      round: n + 1,
      events: script.take(step + 1).toList(),
      backdrop: const AssetImage('assets/fight/eiva.webp'),
      actions: actions,
    );
  }
}

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(),
    home: const _Atlas(),
  ),
);

class _Atlas extends StatefulWidget {
  const _Atlas();
  @override
  State<_Atlas> createState() => _AtlasState();
}

class _AtlasState extends State<_Atlas> {
  final script = atlasScript();
  int i = -1;
  bool landed = false;
  Timer? hit;
  @override
  void dispose() {
    hit?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AtlasFrame(
      script: script,
      step: i,
      landed: landed,
      actions: TextButton(
        onPressed: i == script.length - 1
            ? null
            : () {
                hit?.cancel();
                setState(() {
                  i++;
                  landed = false;
                });
                hit = Timer(
                  const Duration(milliseconds: 800),
                  () => setState(() => landed = true),
                );
              },
        child: const Text('Mostra elemento successivo'),
      ),
    ),
  );
}
