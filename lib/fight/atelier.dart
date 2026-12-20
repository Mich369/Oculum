// Isolated preview of the same editor and stage used in Fight. No game
// bootstrap, campaign data, persistent settings, credentials or networking.
import 'dart:async';
import 'package:flutter/material.dart';

import 'field_ink.dart';
import 'motion.dart';
import 'resolution.dart';
import 'settings.dart';
import 'sound.dart';
import 'stage.dart';

void main() => runApp(const EivaAtelier());

class EivaAtelier extends StatelessWidget {
  const EivaAtelier({super.key, this.onCue});
  final ValueChanged<String>? onCue;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Oculum · Colori del Fight',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
        primary: mint,
        surface: const Color(0xff081d26),
      ),
    ),
    home: _Studio(onCue),
  );
}

class _Studio extends StatefulWidget {
  const _Studio(this.onCue);
  final ValueChanged<String>? onCue;
  @override
  State<_Studio> createState() => _StudioState();
}

class _StudioState extends State<_Studio> {
  final prefs = FightSettings()
    ..detail = Detail.light
    ..flame = false;
  static const names = [
    'Seahold',
    'Perlatore',
    'Polpo',
    'Vitribryn',
    'Voragill',
    'Ossivelum',
    'Palloryn',
    'Squaletto',
  ];
  static const life = [64, 77, 68, 72, 78, 67, 80, 74];
  static const colors = {
    'A': mint,
    'B': coral,
    'C': gold,
    'N': Color(0xffddebf1),
  };
  static const labels = {
    'A': 'Fronde',
    'B': 'Abisso',
    'C': 'Perle',
    'N': 'Neutrali',
  };
  static const initial = FieldInk(
    teams: {
      'A': InkRamp(Color(0xff65f6cf), Color(0xff086dbe), strength: .69),
      'B': InkRamp(Color(0xffffbb51), Color(0xffc31244), strength: .71),
      'C': InkRamp(Color(0xffdba8ff), Color(0xff4737bc), strength: .66),
    },
  );
  String viewer = 'A';
  bool introduced = false;
  bool compare = false;
  bool three = false;
  late final _audio = FightSound(settings: prefs);
  bool _listen = false;
  int cast = 0, attempt = 0;
  final _hp = [...life];
  int _ward = 27, _shield = 8;
  Timer? impact;
  List<FightBeat> hits = const [];
  @override
  void initState() {
    super.initState();
    for (final side in const ['A', 'B']) {
      prefs.setLook('sample-$side', initial, inMemory: true);
    }
  }

  @override
  void dispose() {
    impact?.cancel();
    _audio.dispose();
    prefs.dispose();
    super.dispose();
  }

  Fighter guest(int i) {
    final team = three && i == 6
        ? 'N'
        : three && (i == 1 || i == 4)
        ? 'C'
        : i < 4
        ? 'A'
        : 'B';
    return Fighter(
      id: '$i',
      name: names[i],
      team: team,
      teamName: labels[team]!,
      color: colors[team]!,
      neutral: team == 'N',
      portrait: AssetImage('assets/fight/eiva_$i.webp'),
      hp: _hp[i],
      maxHp: life[i],
      shield: i == 0
          ? 24
          : i == 1
          ? 21
          : i == 4
          ? _shield
          : 0,
      oculum: i == 4 ? _ward : 0,
    );
  }

  // The colour sample has a finite script. Only its explicit replay control
  // resets the sample; changing palettes, perspective or teams never does.
  void _restart() {
    if (impact?.isActive == true) return;
    _audio.stopEffects();
    setState(() {
      introduced = true;
      attempt++;
      cast = 0;
      _ward = 27;
      _shield = 8;
      _hp.setAll(0, life);
      hits = const [];
    });
  }

  void _toggleAudio() {
    setState(() {
      _listen = !_listen;
      if (_listen) _audio.enable();
      _audio.setVisible(_listen);
    });
  }

  void volley() {
    if (!mounted || impact?.isActive == true || cast >= 4) return;
    final next = ++cast;
    final group = 'sample-$attempt-$next';
    final reduced = MediaQuery.disableAnimationsOf(context);
    final (element, skill, strike) = switch (next) {
      1 => ('fuoco', 'Spire di fuoco', Strike.magic),
      2 => ('fulmine', 'Arco elettrico', Strike.magic),
      3 => ('taglio', 'Fendente di marea', Strike.blade),
      _ => ('cura', 'Rugiada delle fronde', Strike.heal),
    };
    final beats = [
      if (next == 4)
        for (final i in [4, 7])
          FightBeat(
            id: '$group-$i',
            groupId: group,
            from: '5',
            to: '$i',
            kind: strike,
            element: element,
            skill: skill,
            contact: Contact.effect,
            healed: i == 4 ? 4 : 12,
          )
      else
        for (final i in [4, 5, 7])
          FightBeat(
            id: '$group-$i',
            groupId: group,
            from: '0',
            to: '$i',
            kind: strike,
            element: element,
            skill: skill,
            natural: 14,
            attack: 21,
            contact: i == 5
                ? Contact.dodge
                : i == 4 && next <= 2
                ? Contact.absorbed
                : Contact.hit,
            hp: i == 7
                ? 8
                : i == 4 && next == 3
                ? 4
                : 0,
            defense: i == 5 ? 25 : 16,
            defenseRoll: i == 5 ? 19 : 10,
            wards: [
              if (i == 4)
                (
                  purple: next <= 2,
                  broken: next > 1,
                  amount: switch (next) {
                    1 => 12,
                    2 => 15,
                    _ => 8,
                  },
                ),
            ],
          ),
    ];
    void damage(FightBeat beat) {
      final i = int.parse(beat.to);
      _hp[i] = (_hp[i] + beat.healed - beat.hp).clamp(0, life[i]);
    }

    void land() {
      if (!mounted) return;
      setState(() {
        for (final beat in beats) {
          for (final layer in beat.wards) {
            if (layer.purple) {
              _ward -= layer.amount;
            } else {
              _shield -= layer.amount;
            }
          }
          if (!reduced && beat.wards.isNotEmpty && beat.hp > 0) {
            impact = Timer(const Duration(milliseconds: 440), () {
              if (mounted) setState(() => damage(beat));
            });
          } else {
            damage(beat);
          }
        }
      });
    }

    setState(() => hits = beats);
    if (reduced) {
      land();
    } else {
      impact = Timer(Duration(milliseconds: beats.first.impact), land);
    }
  }

  // Two synthetic viewers watch the same sample. Each can change the
  // appearance without modifying a Fighter or the other person's settings.
  Widget _views(bool narrow, bool canCompare) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.visibility_outlined, size: 18, color: gold),
      const SizedBox(width: 8),
      Text(
        narrow ? 'Vista' : 'Vista di prova',
        style: const TextStyle(fontWeight: FontWeight.w600, color: gold),
      ),
      const SizedBox(width: 11),
      for (final team in ['A', 'B', if (canCompare) 'both'])
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Semantics(
            selected: (compare && canCompare ? 'both' : viewer) == team,
            child: Tooltip(
              message: team == 'both'
                  ? 'Due visuali private dello stesso Fight di prova'
                  : 'Guarda come un giocatore di ${labels[team]}',
              child: TextButton.icon(
                key: ValueKey('sample_view_$team'),
                icon: Icon(
                  team == 'both'
                      ? Icons.view_week_outlined
                      : (!compare || !canCompare) && viewer == team
                      ? Icons.check_rounded
                      : Icons.person_outline,
                  size: 16,
                ),
                label: Text(team == 'both' ? 'Affianca' : labels[team]!),
                style: TextButton.styleFrom(
                  foregroundColor:
                      (compare && canCompare ? 'both' : viewer) == team
                      ? const Color(0xff061d25)
                      : const Color(0xffe6eced),
                  backgroundColor:
                      (compare && canCompare ? 'both' : viewer) == team
                      ? const Color(0xfff1d998)
                      : const Color(0xff123039),
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  minimumSize: Size(0, narrow ? 36 : 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  setState(() {
                    introduced = true;
                    compare = team == 'both';
                    if (!compare) viewer = team;
                  });
                },
              ),
            ),
          ),
        ),
    ],
  );

  Widget _actions(bool canCompare) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 740;
      final actions = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: OutlinedButton(
              onPressed: () => setState(() => three = !three),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(three ? 'Due squadre' : 'Tre + neutrali'),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('sample_audio'),
            tooltip: _listen ? 'Disattiva suoni' : 'Attiva musica e suoni',
            onPressed: _toggleAudio,
            isSelected: _listen,
            icon: const Icon(Icons.volume_off_outlined, size: 20),
            selectedIcon: const Icon(
              Icons.volume_up_rounded,
              color: gold,
              size: 20,
            ),
          ),
          Flexible(
            child: FilledButton(
              key: const ValueKey('sample_play'),
              onPressed: cast >= 4 ? _restart : volley,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(switch (cast) {
                  3 => 'Prova una cura',
                  4 => 'Ricomincia prova',
                  _ => 'Prova un colpo',
                }),
              ),
            ),
          ),
        ],
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        child: Flex(
          direction: compact ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _views(compact, canCompare),
            ),
            if (compact)
              const SizedBox(height: 3)
            else
              const SizedBox(width: 30),
            if (compact) actions else Flexible(child: actions),
          ],
        ),
      );
    },
  );

  Widget _board(String side, {required bool pair, required bool canCompare}) =>
      EivaStage(
        key: ValueKey((
          pair ? 'sample_compared_$side' : 'personal_preview',
          attempt,
        )),
        title: pair ? 'Vista di ${labels[side]}' : 'La chiusa di Eiva',
        actors: [
          for (final n in const [5, 0, 4, 2, 7, 1, 6, 3]) guest(n),
        ],
        active: cast == 4 ? '5' : '0',
        round: 2,
        viewerTeam: side,
        inkScope: 'sample-$side',
        events: hits,
        onCue: pair && side == 'B'
            ? null
            : widget.onCue ?? (_listen ? _audio.play : null),
        previewSettings: prefs,
        openEditor: !introduced && !pair,
        backdrop: const AssetImage('assets/fight/eiva.webp'),
        monster: const AssetImage('assets/fight/squaletto.webp'),
        onTap: (_) => volley(),
        actions: pair ? null : _actions(canCompare),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff04151d),
    body: LayoutBuilder(
      builder: (context, box) {
        final canCompare = box.maxWidth >= 1100 && box.maxHeight >= 565;
        if (!compare || !canCompare) {
          return _board(viewer, pair: false, canCompare: canCompare);
        }
        return SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Expanded(child: _board('A', pair: true, canCompare: true)),
                    const VerticalDivider(
                      width: 2,
                      thickness: 2,
                      color: Color(0xff887345),
                    ),
                    Expanded(child: _board('B', pair: true, canCompare: true)),
                  ],
                ),
              ),
              _actions(true),
            ],
          ),
        );
      },
    ),
  );
}
