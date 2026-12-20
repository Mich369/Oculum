// Standalone, offline entry point. No campaign, game bootstrap or storage.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'motion.dart';
import 'resolution.dart';
import 'settings.dart';
import 'stage.dart';

void main() => runApp(const EivaDeviceBenchmark());

const _night = Color(0xff04151d);
const _surface = Color(0xff0a212b);
const _line = Color(0xff32545e);
const _pale = Color(0xffbed5d7);
const _warmupMs = 2800;
const _measureMs = 12000;

enum _Mode {
  flutter('Leggero · Flutter', Detail.light, false),
  light('Leggero · Flame', Detail.light, true),
  balanced('Bilanciato · Flame', Detail.balanced, true),
  full('Completo · Flame', Detail.full, true);

  const _Mode(this.label, this.detail, this.flame);
  final String label;
  final Detail detail;
  final bool flame;
}

String _decimal(num value) => value.toStringAsFixed(1).replaceFirst('.', ',');

/// Intervals between consecutive Flutter frame callbacks. Includes late
/// frames and the entire last interval. This is not a GPU execution timer.
class DeviceFrameReport {
  factory DeviceFrameReport(List<int> micros) {
    if (micros.isEmpty || micros.any((v) => v <= 0)) {
      throw ArgumentError('Servono intervalli di frame positivi');
    }
    final sorted = List<int>.of(micros)..sort();
    final count = sorted.length;
    int percentile(int p) => sorted[(count * p / 100).ceil() - 1];
    return DeviceFrameReport._(
      count: count,
      durationUs: micros.reduce((a, b) => a + b),
      p50: percentile(50),
      p95: percentile(95),
      p99: percentile(99),
      peak: sorted.last,
      stalls: sorted.where((v) => v > 50000).length,
    );
  }
  const DeviceFrameReport._({
    required this.count,
    required this.durationUs,
    required this.p50,
    required this.p95,
    required this.p99,
    required this.peak,
    required this.stalls,
  });
  final int count, durationUs, p50, p95, p99, peak, stalls;
  double get fps => count * Duration.microsecondsPerSecond / durationUs;
  bool get comparable =>
      count >= 60 && peak <= 2000000 && durationUs >= _measureMs * 1000;
  String get advice {
    if (!comparable) {
      return 'Troppo pochi frame o un blocco lungo. Ripeti la prova.';
    }
    if (p95 <= 18000 && p99 <= 22000 && peak <= 35000) {
      return 'Cadenza regolare anche per un obiettivo di 60 FPS.';
    }
    if (p95 <= 34000 && p99 <= 50000 && peak <= 100000) {
      return 'Cadenza adatta a circa 30 FPS. Per puntare a 60 prova meno effetti.';
    }
    return 'Scatti visibili in questa prova. Confronta i due profili Leggero.';
  }
}

// The same script is played for each renderer. The warm-up includes a ray,
// a barrier and a full impact, so image loading is outside the sample.
FightBeat _hit(
  String id,
  int from,
  int to,
  Strike kind,
  String title,
  String element, {
  int loss = 0,
  int defense = 12,
  int shield = 0,
  bool shatter = false,
  int ward = 0,
  bool dodge = false,
  String group = '',
}) => FightBeat(
  id: id,
  groupId: group,
  from: '$from',
  to: '$to',
  skill: title,
  kind: kind,
  element: element,
  natural: 15,
  attack: 22,
  defenseRoll: defense - 6,
  defense: defense,
  hp: loss,
  contact: dodge
      ? Contact.dodge
      : loss > 0
      ? Contact.hit
      : Contact.absorbed,
  wards: [
    if (ward > 0) (purple: true, broken: true, amount: ward),
    if (shield > 0) (purple: false, broken: shatter, amount: shield),
  ],
);

final _script = [
  (
    at: -_warmupMs,
    hits: [
      _hit('marea', 5, 0, Strike.beam, 'Raggio di marea', 'acqua', shield: 14),
    ],
  ),
  (
    at: 0,
    hits: [
      _hit(
        'luce',
        0,
        4,
        Strike.beam,
        'Lama di luce',
        'fulmine',
        ward: 11,
        shield: 8,
        shatter: true,
        loss: 6,
      ),
    ],
  ),
  (
    at: 2700,
    hits: [
      _hit(
        'fauci',
        4,
        2,
        Strike.blade,
        'Fauci a spirale',
        'bestiale',
        defense: 24,
        dodge: true,
      ),
    ],
  ),
  (
    at: 4700,
    hits: [
      _hit(
        'sale-1',
        7,
        0,
        Strike.area,
        'Tempesta di sale',
        'fulmine',
        group: 'sale',
        shield: 10,
        shatter: true,
      ),
      _hit(
        'sale-2',
        7,
        1,
        Strike.area,
        'Tempesta di sale',
        'fulmine',
        group: 'sale',
        shield: 14,
        defense: 15,
      ),
      _hit(
        'sale-3',
        7,
        4,
        Strike.area,
        'Tempesta di sale',
        'fulmine',
        group: 'sale',
        loss: 12,
        defense: 14,
      ),
    ],
  ),
  (
    at: 7100,
    hits: [
      _hit(
        'spine',
        2,
        1,
        Strike.volley,
        'Spine di corallo',
        'perforante',
        shield: 7,
        shatter: true,
        loss: 8,
      ),
    ],
  ),
  (
    at: 9450,
    hits: [
      _hit('ombra', 1, 5, Strike.beam, 'Dardo d’ombra', 'ombra', loss: 11),
    ],
  ),
];

const _names = [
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

List<Fighter> _cast(Iterable<FightBeat> settled) {
  final life = List.of(_life);
  final shields = [24, 21, 0, 0, 8, 0, 0, 0];
  final wards = [0, 0, 0, 0, 11, 0, 0, 0];
  for (final hit in settled) {
    final i = int.parse(hit.to);
    life[i] -= hit.hp;
    for (final seal in hit.wards) {
      (seal.purple ? wards : shields)[i] -= seal.amount;
    }
  }
  return [
    for (final i in [5, 0, 4, 2, 7, 1, 6, 3])
      Fighter(
        id: '$i',
        name: _names[i],
        team: i == 1 || i == 4
            ? 'C'
            : i < 4
            ? 'A'
            : 'B',
        teamName: i == 1 || i == 4
            ? 'Perle'
            : i < 4
            ? 'Fronde'
            : 'Abisso',
        color: i == 1 || i == 4
            ? gold
            : i < 4
            ? mint
            : coral,
        portrait: AssetImage('assets/fight/eiva_$i.webp'),
        hp: life[i],
        maxHp: _life[i],
        shield: shields[i],
        oculum: wards[i],
      ),
  ];
}

typedef _Frame = ({int at, List<Fighter> actors, List<FightBeat> events});
final _idle = (
  at: -_warmupMs - 1,
  actors: _cast(const []),
  events: const <FightBeat>[],
);

// Precompute only the visible changes. During a run the stage owns its own
// animation. The measurement loop never rebuilds the entire app every tick.
final _frames = _timeline();
List<_Frame> _timeline() {
  int impact(int start, FightBeat hit) =>
      start + hit.impact + 440 * hit.wards.length;
  final changes = <int>{
    for (final cue in _script) ...[
      cue.at,
      for (final hit in cue.hits) impact(cue.at, hit),
    ],
  }.toList()..sort();
  return [
    for (final ms in changes)
      (
        at: ms,
        actors: _cast([
          for (final cue in _script)
            for (final hit in cue.hits)
              if (impact(cue.at, hit) <= ms) hit,
        ]),
        events: [
          for (final cue in _script)
            if (cue.at <= ms) ...cue.hits,
        ],
      ),
  ];
}

class EivaDeviceBenchmark extends StatelessWidget {
  const EivaDeviceBenchmark({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Eiva · Prova grafica',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
        primary: mint,
        onPrimary: _night,
        surface: _surface,
        onSurface: ivory,
      ),
      scaffoldBackgroundColor: _night,
      dividerColor: _line,
      useMaterial3: true,
    ),
    home: const _Bench(),
  );
}

class _Bench extends StatefulWidget {
  const _Bench();
  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _preview = FightSettings();
  final _results = <_Mode, DeviceFrameReport>{};
  final _intervals = <int>[];
  final _time = ValueNotifier<int>(-_warmupMs);
  late final Ticker _clock;
  Timer? _timer;
  _Mode _mode = _Mode.flutter;
  bool _all = false;
  bool _running = false;
  bool _reduced = false;
  int? _first, _previous;
  int _revision = 0, _taps = 0;
  _Frame _scene = _idle;
  String _message = '';
  Size? _size;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = createTicker(_tick);
    _configure(_Mode.flutter);
  }

  void _configure(_Mode mode) {
    _mode = mode;
    _preview
      ..detail = mode.detail
      ..flame = mode.flame;
    _revision++;
    _scene = _idle;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    final enabled = TickerMode.valuesOf(context).enabled;
    final size = MediaQuery.sizeOf(context);
    final resized = _size != null && size != _size;
    _size = size;
    if (resized && _results.isNotEmpty) {
      _results.clear();
      _message = 'Dimensioni cambiate. Ripeti la prova sul nuovo campo.';
    }
    if ((_running || _timer != null) && (_reduced || resized || !enabled)) {
      _reset('Prova interrotta. Riparti quando lo schermo è stabile.');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && (_running || _timer != null)) {
      setState(
        () => _reset('Prova interrotta in pausa. Nessun dato parziale.'),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    _timer?.cancel();
    _time.dispose();
    _preview.dispose();
    super.dispose();
  }

  void _reset(String message) {
    _clock.stop();
    _timer?.cancel();
    _timer = null;
    _running = false;
    _message = message;
    _configure(_all ? _Mode.flutter : _mode);
  }

  void _begin(_Mode mode) {
    _clock.stop();
    _timer?.cancel();
    _intervals.clear();
    _first = _previous = null;
    _time.value = -_warmupMs;
    setState(() {
      if (_all && mode == _Mode.flutter) _results.clear();
      _message = '';
      _running = true;
      _configure(mode);
    });
    final run = _revision;
    // Mount a stage with an empty ledger before sending the warm-up event.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _running && run == _revision) _clock.start();
    });
    _timer = Timer(const Duration(seconds: 23), () {
      setState(() => _reset('Prova interrotta per un blocco prolungato.'));
    });
  }

  void _tick(Duration elapsed) {
    final us = elapsed.inMicroseconds;
    int ms = elapsed.inMilliseconds - _warmupMs;
    if (ms >= 0) {
      _first ??= us;
      final previous = _previous;
      if (previous != null && us > previous) _intervals.add(us - previous);
      _previous = us;
      ms = (us - _first!) ~/ 1000;
      if (ms >= _measureMs) {
        // Keep the most recent card on top, even after repeating a mode.
        _results.remove(_mode);
        _results[_mode] = DeviceFrameReport(_intervals);
        if (_all && _mode != _Mode.full) {
          _begin(_Mode.values[_mode.index + 1]);
        } else {
          setState(() => _reset('Prova conclusa'));
        }
        return;
      }
    }
    if (ms ~/ 100 != _time.value ~/ 100 || ms == 0) _time.value = ms;
    final scene = _frames.lastWhere((f) => f.at <= ms);
    if (_scene.at != scene.at) setState(() => _scene = scene);
  }

  // Free taps are outside the timed replay and cannot enter its sample.
  void _tryRay(Fighter target) {
    if (_running || _reduced || _timer != null) return;
    final hit = _hit(
      'libero-${_taps++}',
      target.team == 'B' ? 0 : 5,
      int.parse(target.id),
      Strike.beam,
      'Raggio di marea',
      'acqua',
      shield: target.shield ?? 0,
      shatter: true,
      ward: target.oculum ?? 0,
      loss: 3,
    );
    setState(() {
      _message = 'Raggio libero · fuori misura';
      _scene = (at: 0, actors: _idle.actors, events: [hit]);
    });
    _timer = Timer(
      Duration(milliseconds: hit.impact + 440 * hit.wards.length),
      () {
        setState(() => _scene = (at: 0, actors: _cast([hit]), events: [hit]));
        _timer = Timer(const Duration(milliseconds: 1250), () {
          setState(() => _reset(''));
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = AbsorbPointer(
      absorbing: _running || _reduced,
      child: EivaStage(
        key: ValueKey(_revision),
        title: 'La chiusa di Eiva',
        actors: _scene.actors,
        active: _scene.events.lastOrNull?.from ?? '5',
        round: 3,
        events: _scene.events,
        backdrop: const AssetImage('assets/fight/eiva.webp'),
        viewerTeam: 'A',
        previewSettings: _preview,
        demo: true,
        onTap: _tryRay,
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 940 ||
                (box.maxWidth >= 560 && box.maxWidth > box.maxHeight * 1.16);
            final panel = _panel();
            if (wide) {
              return Row(
                children: [
                  Expanded(child: field),
                  const VerticalDivider(width: 1, color: _line),
                  SizedBox(
                    width: (box.maxWidth * .32).clamp(258, 380),
                    child: panel,
                  ),
                ],
              );
            }
            final height = math.min(
              box.maxHeight * .56,
              math.max(box.maxHeight - 230, box.maxHeight * .44),
            );
            return Column(
              children: [
                SizedBox(height: height, child: field),
                const Divider(height: 1, color: _line),
                Expanded(child: panel),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _panel() => ColoredBox(
    color: _surface,
    child: Column(
      children: [
        Expanded(
          child: ListView(
            key: ValueKey((_running, _mode)),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            children: [
              const Row(
                children: [
                  Icon(Icons.insights, color: mint, size: 22),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Prova grafica',
                      style: TextStyle(
                        color: ivory,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_running)
                _progress()
              else ...[
                _selector(),
                const SizedBox(height: 10),
                if (_reduced)
                  const Text(
                    'Movimento ridotto attivo. Gli effetti restano fermi e la prova è sospesa.',
                    style: TextStyle(color: gold),
                  )
                else if (_message.isNotEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Text(_message, style: const TextStyle(color: gold)),
                  )
                else ...[
                  Text(
                    _all
                        ? 'Tutti i profili, da Leggero Flutter. Circa un minuto.'
                        : 'Un giro di 15 secondi. Tocca una pedina per provare il raggio fuori misura.',
                    style: const TextStyle(color: ivory, height: 1.32),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '8 pedine, 3 squadre. Dopo 2,8 s di riscaldamento, 12 s di raggi, schivate e colpi ad area.',
                    style: TextStyle(color: _pale, height: 1.32),
                  ),
                ],
              ],
              if (_results.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final entry in _results.entries.toList().reversed)
                  _card(entry.key, entry.value),
                const Text(
                  'Il p95 indica il tempo entro cui si completa il 95% degli intervalli tra frame. '
                  'Per confrontare i profili, cerca p95 e p99 bassi a parità di schermo.',
                  style: TextStyle(color: ivory, height: 1.37),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Cadenza dei frame Flutter, non tempo GPU. Risultati solo in memoria, senza invii o modifiche al gioco.',
                style: TextStyle(color: _pale, height: 1.35, fontSize: 13),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _line),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const ValueKey('device_run'),
              style: FilledButton.styleFrom(
                backgroundColor: _running ? gold : mint,
                foregroundColor: _night,
                minimumSize: const Size(0, 48),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _running
                  ? () => setState(
                      () => _reset(
                        'Prova interrotta. Il giro incompleto è escluso.',
                      ),
                    )
                  : _reduced
                  ? null
                  : () => _begin(_all ? _Mode.flutter : _mode),
              icon: Icon(
                _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
              ),
              label: Text(_running ? 'Interrompi' : 'Avvia'),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _selector() => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: _night,
      border: Border.all(color: _line),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        key: const ValueKey('device_mode'),
        value: _all ? -1 : _mode.index,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        isExpanded: true,
        iconEnabledColor: mint,
        dropdownColor: _surface,
        borderRadius: BorderRadius.circular(10),
        style: const TextStyle(
          color: ivory,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
        items: [
          for (final mode in _Mode.values)
            DropdownMenuItem(
              value: mode.index,
              child: Text(
                mode.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          const DropdownMenuItem(
            value: -1,
            child: Text(
              'Confronta tutti',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
        onChanged: (choice) {
          if (choice == null) return;
          setState(() {
            _all = choice == -1;
            _mode = _all ? _Mode.flutter : _Mode.values[choice];
            _reset('');
          });
        },
      ),
    ),
  );

  Widget _progress() => ValueListenableBuilder<int>(
    valueListenable: _time,
    builder: (_, ms, _) {
      final warm = ms < 0;
      final left = ((warm ? -ms : _measureMs - ms) / 1000).ceil();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_all ? "${_mode.index + 1}/4   ·   " : ""}${_mode.label}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: mint,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: (ms + _warmupMs) / (_measureMs + _warmupMs),
            color: warm ? gold : mint,
            backgroundColor: _line,
            minHeight: 5,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 10),
          Text(
            '${warm ? "Riscaldamento" : "Misurazione"} · ${left}s',
            style: const TextStyle(color: ivory, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tieni la scena in primo piano e lo schermo fermo.',
            style: TextStyle(color: _pale),
          ),
        ],
      );
    },
  );

  Widget _card(_Mode mode, DeviceFrameReport row) => Container(
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(12),
      color: _night,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 10,
          children: [
            Text(
              mode.label,
              style: const TextStyle(color: gold, fontWeight: FontWeight.w700),
            ),
            Text(
              '${_decimal(row.fps)} FPS',
              style: const TextStyle(color: mint, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final stat in [
              ('p50', row.p50),
              ('p95', row.p95),
              ('p99', row.p99),
              ('Picco', row.peak),
            ])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stat.$1,
                    style: const TextStyle(color: _pale, fontSize: 12),
                  ),
                  Text(
                    '${_decimal(stat.$2 / 1000)} ms',
                    style: const TextStyle(
                      color: ivory,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 9),
        Text(
          '${row.count} intervalli in ${_decimal(row.durationUs / 1000000)} s · ${row.stalls} oltre 50 ms',
          style: const TextStyle(color: _pale, fontSize: 12),
        ),
        const SizedBox(height: 9),
        Text(row.advice, style: const TextStyle(color: ivory, height: 1.32)),
      ],
    ),
  );
}
