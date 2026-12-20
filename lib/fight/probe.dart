import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'resolution.dart';
import 'settings.dart';

/// Keep the OS accessibility setting separate from the sheet's low-motion
/// default. Only the Fight route and its test opt in to this exception.
class FightMotionScope extends StatelessWidget {
  const FightMotionScope({
    super.key,
    required this.sheetGraphics,
    required this.fightGraphics,
    required this.child,
  });
  final bool sheetGraphics;
  final ValueListenable<bool> fightGraphics;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: fightGraphics,
      child: MediaQuery(
        data: media.copyWith(
          disableAnimations: media.disableAnimations || !sheetGraphics,
        ),
        child: child,
      ),
      builder: (_, enabled, child) => _FightMotion(
        disabled: media.disableAnimations || !enabled,
        child: child!,
      ),
    );
  }
}

class _FightMotion extends InheritedWidget {
  const _FightMotion({required this.disabled, required super.child});
  final bool disabled;

  @override
  bool updateShouldNotify(_FightMotion oldWidget) =>
      oldWidget.disabled != disabled;
}

bool fightMotionDisabled(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_FightMotion>()?.disabled ??
    MediaQuery.disableAnimationsOf(context);

Widget fightMotion(BuildContext context, Widget child) => MediaQuery(
  data: MediaQuery.of(
    context,
  ).copyWith(disableAnimations: fightMotionDisabled(context)),
  child: child,
);

typedef _Stats = ({int p95, int p99, int peak});

_Stats? _stats(List<int> micros) {
  if (micros.isEmpty || micros.any((x) => x <= 0 || x > 250000)) return null;
  final sorted = List<int>.of(micros)..sort();
  int percentile(double fraction) =>
      sorted[(sorted.length * fraction).ceil() - 1];
  return (p95: percentile(.95), p99: percentile(.99), peak: sorted.last);
}

Detail _budget(_Stats stats) {
  if (stats.p95 <= 18000 && stats.p99 <= 22000 && stats.peak <= 35000) {
    return Detail.full;
  }
  if (stats.p95 <= 24000 && stats.p99 <= 34000 && stats.peak <= 56000) {
    return Detail.balanced;
  }
  return Detail.light;
}

Detail suggestedProfile(List<int> micros) {
  final stats = _stats(micros);
  return stats == null || micros.length < 45 ? Detail.light : _budget(stats);
}

/// Compare identical light scenes before increasing particle and glow detail.
/// Only a profile actually measured within its budget can be selected.
class FightProbePlan {
  FightProbePlan({required this.allowFlame});
  final bool allowFlame;
  Detail detail = Detail.light;
  bool flame = false;
  bool _reliable = true;
  bool? get preferredFlame => _reliable ? flame : null;
  _Stats? _flutter;
  final _report = <String>[];
  String get report => [
    'Scena ridotta · profilo consigliato ${fightProfiles[detail]}',
    ..._report,
  ].join('\n');

  /// Returns true on completion. Missing paints or a stall invalidate the
  /// trial, even if the remaining samples would look unusually smooth.
  bool record(List<int> micros) {
    final stats = _stats(micros);
    final renderer = flame ? 'Flame' : 'Flutter';
    final label = '$renderer · ${fightProfiles[detail]}';
    if (stats == null ||
        micros.length < 24 ||
        micros.fold<int>(0, (a, b) => a + b) < 800000) {
      _report.add(
        '$label · ${micros.length} intervalli · misura non affidabile',
      );
      detail = Detail.light;
      _reliable = false;
      // The first pass can include slow image decoding. Still exercise the
      // light Flame scene, but don't promote or switch based on partial data.
      if (!flame && allowFlame) {
        flame = true;
        return false;
      }
      return true;
    }
    String ms(int value) => (value / 1000).toStringAsFixed(1);
    _report.add(
      '$label · ${micros.length} intervalli · p95 ${ms(stats.p95)} ms · p99 ${ms(stats.p99)} ms',
    );
    if (!_reliable) return true;
    if (!flame && allowFlame) {
      _flutter = stats;
      flame = true;
      return false;
    }
    final budget = micros.length < 45 ? Detail.light : _budget(stats);
    if (detail == Detail.light) {
      if (budget == Detail.light) {
        final baseline = _flutter;
        // A low refresh rate shared by both renderers is not a Flame penalty.
        if (baseline != null &&
            (stats.p95 > baseline.p95 * 1.15 &&
                    stats.p95 - baseline.p95 > 2000 ||
                stats.p99 > baseline.p99 * 1.5 &&
                    stats.p99 - baseline.p99 > 12000)) {
          flame = false;
        }
        return true;
      }
      detail = Detail.balanced;
      return false;
    }
    if (detail == Detail.balanced) {
      if (budget != Detail.full) {
        detail = budget;
        return true;
      }
      detail = Detail.full;
      return false;
    }
    if (budget != Detail.full) detail = Detail.balanced;
    return true;
  }
}

/// Lives on the home route after local data is ready. The clock itself belongs
/// to the overlay, so a rerun opened from a full-screen Fight stays visible.
class LocalFightProbe extends StatefulWidget {
  const LocalFightProbe({super.key, required this.graphics, this.settings});
  final ValueListenable<bool> graphics;
  final FightSettings? settings;
  @override
  State<LocalFightProbe> createState() => _ProbeState();
}

class _ProbeState extends State<LocalFightProbe> with WidgetsBindingObserver {
  late final prefs = widget.settings ?? fightSettings;
  OverlayEntry? _entry;
  bool _deferred = false;
  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    rerunFightProbe = _again;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await prefs.load();
      if (mounted && prefs.needsProbe) _run(false);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_deferred || ModalRoute.isCurrentOf(context) == false) return;
    _deferred = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && prefs.needsProbe) _run(false);
    });
  }

  void _again() => _run(true);

  void _run(bool requested) {
    if (!mounted || _entry != null) return;
    // The automatic trial belongs to the home page. Its root-overlay
    // skip button would otherwise intercept Fight controls on phones.
    // Only the explicit rerun may appear above another route.
    final home = requested ? null : ModalRoute.of(context);
    if (home?.isCurrent == false) {
      _deferred = true;
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final reason = switch (true) {
      _ when !_foreground => 'Torna in primo piano e riprova.',
      _ when !widget.graphics.value =>
        'In Impostazioni › Aspetto scegli «Solo Fight» o «Scheda e Fight».',
      _ when !prefs.motion =>
        'Attiva «Animazioni» in Grafica e suoni del Fight.',
      _ when fightMotionDisabled(context) =>
        'È attiva la riduzione del movimento del dispositivo.',
      _ when overlay == null =>
        'Il test non è disponibile in questa schermata.',
      _ => null,
    };
    if (reason != null) {
      if (requested) {
        // A blocked request hasn't started. Keep the last actual measurement.
        ScaffoldMessenger.maybeOf(
          context,
        )?.showSnackBar(SnackBar(content: Text('Test non avviato. $reason')));
      } else {
        prefs.probeResult(
          Detail.light,
          !_foreground
              ? 'Test interrotto'
              : overlay == null
              ? 'Test non disponibile'
              : 'Test saltato · effetti disattivati',
        );
      }
      return;
    }
    prefs.beginProbe();
    final manual = prefs.manual;
    final flame = prefs.flame;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      maintainState: true,
      builder: (context) => _Trial(
        allowFlame: prefs.mayProbeFlame,
        allowed: () =>
            mounted &&
            identical(_entry, entry) &&
            home?.isCurrent != false &&
            widget.graphics.value &&
            prefs.motion &&
            prefs.flame == flame &&
            (requested ? prefs.manual == manual : !prefs.manual),
        finish: (text, plan) {
          if (mounted && identical(_entry, entry)) _finish(text, plan);
        },
      ),
    );
    _entry = entry;
    overlay!.insert(entry);
  }

  void _finish(String text, [FightProbePlan? plan]) {
    final entry = _entry;
    if (entry == null) return;
    _entry = null;
    entry.remove();
    entry.dispose();
    prefs.probeResult(
      plan?.detail ?? Detail.light,
      text,
      useFlame: plan?.preferredFlame,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _finish('Test interrotto');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (rerunFightProbe == _again) rerunFightProbe = null;
    final entry = _entry;
    if (entry != null) {
      _entry = null;
      entry.remove();
      entry.dispose();
      // A settings view may still be mounted while this route is being removed.
      final current = prefs;
      scheduleMicrotask(() {
        if (current.probing) {
          current.probeResult(Detail.light, 'Test interrotto');
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Trial extends StatefulWidget {
  const _Trial({
    required this.allowed,
    required this.allowFlame,
    required this.finish,
  });
  final bool Function() allowed;
  final bool allowFlame;
  final void Function(String, FightProbePlan?) finish;
  @override
  State<_Trial> createState() => _TrialState();
}

class _TrialState extends State<_Trial> with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 1200);
  static const _warmup = 200000;
  late final plan = FightProbePlan(allowFlame: widget.allowFlame);
  late final AnimationController clock;
  final samples = <int>[];
  int? previous;
  bool stopping = false;
  Timer? timeout;

  @override
  void initState() {
    super.initState();
    clock = AnimationController(vsync: this, duration: _duration)
      ..addListener(_check)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _next());
        }
      });
    timeout = Timer(const Duration(seconds: 6), () => _stop('Test interrotto'));
    // Let the overlay paint once before starting the warm-up. The first
    // frame may have spent most of its time building the underlying app.
    scheduleMicrotask(() {
      if (mounted && !stopping) clock.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (fightMotionDisabled(context) || !TickerMode.valuesOf(context).enabled) {
      _deferStop();
    }
  }

  void _deferStop() {
    if (stopping) return;
    stopping = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.finish('Test interrotto', null);
    });
  }

  void _check() {
    if (!widget.allowed()) _deferStop();
  }

  void _stop(String reason) {
    if (!mounted || stopping) return;
    stopping = true;
    widget.finish(reason, null);
  }

  // Count distinct paints, not ticks of a controller that might be hidden.
  void _painted() {
    if (stopping || !mounted) return;
    if (clock.value * _duration.inMicroseconds < _warmup) return;
    // The animation value clamps at 1. A late final frame must still count
    // for its full interval, just like every other visible frame.
    final now = WidgetsBinding.instance.currentFrameTimeStamp.inMicroseconds;
    final last = previous;
    if (last != null && now > last) samples.add(now - last);
    previous = now;
  }

  void _next() {
    if (!mounted || stopping) return;
    if (!widget.allowed()) return _stop('Test interrotto');
    if (plan.record(samples)) {
      stopping = true;
      widget.finish(plan.report, plan);
      return;
    }
    previous = null;
    samples.clear();
    setState(() {});
    clock.forward(from: 0);
  }

  @override
  void dispose() {
    timeout?.cancel();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = plan.flame ? 'Flame' : 'Flutter';
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: SizedBox(
            width: 320,
            height: 148,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xf504151d),
                      border: Border.all(color: const Color(0xff386065)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(
                          height: 46,
                          child: Padding(
                            padding: EdgeInsets.only(left: 12, right: 80),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Grafica automatica',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  inherit: false,
                                  fontSize: 15,
                                  color: ivory,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (_, box) {
                              final w = box.maxWidth;
                              final y = box.maxHeight * .42;
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  for (final (x, i, col) in [
                                    (.14, 0, mint),
                                    (.5, 2, gold),
                                    (.86, 7, coral),
                                  ])
                                    Positioned(
                                      left: x * (w - 40),
                                      top: i == 2 ? box.maxHeight - 41 : y - 20,
                                      child: CircleAvatar(
                                        radius: 20,
                                        backgroundColor: col,
                                        child: ClipOval(
                                          child: Image.asset(
                                            'assets/fight/eiva_$i.webp',
                                            width: 35,
                                            height: 35,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(Icons.person),
                                          ),
                                        ),
                                      ),
                                    ),
                                  FlightLayer(
                                    key: ValueKey(plan.flame),
                                    data: _TrialPainter(
                                      clock,
                                      ImpactGeometry(
                                        Offset(.14 * (w - 40) + 20, y),
                                        Offset(.86 * (w - 40) + 20, y),
                                        24,
                                      ),
                                      plan.detail,
                                      _painted,
                                      _deferStop,
                                    ),
                                    flame: plan.flame,
                                  ),
                                  Align(
                                    alignment: Alignment.topCenter,
                                    child: Text(
                                      '$title  ·  ${fightProfiles[plan.detail]}',
                                      style: const TextStyle(
                                        inherit: false,
                                        fontSize: 12,
                                        color: gold,
                                      ),
                                    ),
                                  ),
                                  for (final (x, label, tint) in [
                                    (-.72, '21', mint),
                                    (.72, '16', coral),
                                  ])
                                    Align(
                                      alignment: Alignment(x, .92),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.casino_outlined,
                                            size: 15,
                                            color: tint,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            label,
                                            style: const TextStyle(
                                              inherit: false,
                                              fontSize: 14,
                                              color: ivory,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 4,
                  top: 0,
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextButton(
                      style: TextButton.styleFrom(foregroundColor: mint),
                      onPressed: () => _stop('Test saltato'),
                      child: const Text('Salta'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrialPainter extends FlightPainter {
  _TrialPainter(
    Animation<double> clock,
    ImpactGeometry geometry,
    Detail detail,
    this.painted,
    this.failed,
  ) : super(clock, _beam, geometry, detail, cyan);
  final VoidCallback painted;
  final VoidCallback failed;
  static const _beam = FightBeat(
    id: 'probe',
    from: 'a',
    to: 'b',
    kind: Strike.beam,
    contact: Contact.hit,
    attack: 21,
    defense: 16,
    hp: 3,
    wards: [
      (purple: true, broken: true, amount: 11),
      (purple: false, broken: true, amount: 8),
    ],
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    try {
      super.paint(canvas, size);
      painted();
    } catch (_) {
      failed();
    }
  }
}
