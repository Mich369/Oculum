import 'dart:math' show cos, min, pi, sin;

import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';

class OculumLiteGhostPossession extends StatelessWidget {
  const OculumLiteGhostPossession({
    super.key,
    required this.status,
    required this.onTap,
    this.blockedReason,
    this.onStabilize,
    this.releaseShortcutTaken = false,
  });

  static const _sigil = 'assets/oculum/lite/sigillo-possesso-ink.png';
  static const _bone = Color(0xffefe3d2);
  static const _silver = Color(0xffe6c6fb);

  final LiteGhostPossessionStatus? status;
  final VoidCallback onTap;
  final String? blockedReason;
  final VoidCallback? onStabilize;
  final bool releaseShortcutTaken;

  @override
  Widget build(BuildContext context) {
    final possession = status;
    final reason = blockedReason;
    if (possession == null && reason != null) {
      return IgnorePointer(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: Card(
            color: const Color(0xfa22182a),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                reason,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _bone, fontSize: 12),
              ),
            ),
          ),
        ),
      );
    }
    final controlling = possession?.controlling == true;
    final timed = possession?.timed == true;
    final action = possession == null
        ? 'Possessione'
        : controlling
        ? 'Libera il corpo'
        : timed
        ? 'Premi nel varco'
        : 'Premi rapidamente';
    final buttonStyle = FilledButton.styleFrom(
      backgroundColor: const Color(0xff493254),
      foregroundColor: _bone,
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    final command = FilledButton.tonal(
      style: buttonStyle,
      onPressed: onTap,
      child: Text(
        controlling && releaseShortcutTaken ? action : 'R · $action',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12),
      ),
    );
    if (possession == null) return command;
    if (controlling) {
      final life = possession.bodyLife;
      final maxLife = possession.bodyMaxLife;
      final lifeLabel = '${life.ceil()} / ${maxLife.ceil()}';
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Card(
          color: const Color(0xfa22182a),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Possessione · ${possession.targetName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _bone, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  'Vita del corpo · $lifeLabel',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _silver, fontSize: 11),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 144,
                  child: ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: maxLife > 0 ? (life / maxLife).clamp(0.0, 1.0) : 0,
                      minHeight: 4,
                      borderRadius: BorderRadius.circular(2),
                      backgroundColor: const Color(0xff493254),
                      color: _silver,
                    ),
                  ),
                ),
                if (possession.bodyStabilized)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Corpo stabilizzato',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _silver, fontSize: 11),
                    ),
                  ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    command,
                    if (!possession.bodyStabilized && onStabilize != null)
                      Tooltip(
                        message: 'Consuma l’Occhio dell’Anima su questo corpo',
                        child: FilledButton.tonal(
                          style: buttonStyle,
                          onPressed: onStabilize,
                          child: const Text(
                            'E · Stabilizza',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    final taps = possession.taps;
    final required = possession.requiredTaps;

    return LayoutBuilder(
      builder: (context, limits) {
        const dialSize = 228.0;
        final available = min(limits.maxWidth, limits.maxHeight * .54);
        return SizedBox.square(
          dimension: min(dialSize, available),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox.square(
              dimension: dialSize,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          Color(0xfa22182a),
                          Color(0xf516111c),
                          Color(0x0016111c),
                        ],
                        stops: [.50, .79, .98],
                      ),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Image.asset(
                    _sigil,
                    fit: BoxFit.contain,
                    cacheWidth: 384,
                    excludeFromSemantics: true,
                  ),
                  if (timed) CustomPaint(painter: _PossessionDial(possession)),
                  Center(
                    child: SizedBox(
                      width: 140,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            possession.targetName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontFamily: 'Garamond',
                                  color: _bone,
                                  fontWeight: FontWeight.w700,
                                  height: 1.12,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            label: '$taps su $required pressioni',
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var index = 0; index < required; index++)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                    child: Transform.rotate(
                                      angle: pi / 4,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: index < taps
                                              ? _silver
                                              : const Color(0xff26192a),
                                          border: Border.all(color: _silver),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          command,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PossessionDial extends CustomPainter {
  const _PossessionDial(this.status);

  final LiteGhostPossessionStatus status;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .354;
    final ring = Rect.fromCircle(center: center, radius: radius);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xff775883);
    canvas.drawCircle(center, radius, stroke);
    double angle(double part) => 2 * pi * part - pi / 2;
    canvas.drawArc(
      ring,
      angle(status.windowStart),
      2 * pi * (status.windowEnd - status.windowStart),
      false,
      stroke
        ..strokeWidth = 6
        ..color = OculumLiteGhostPossession._silver,
    );
    final cursorAngle = angle(status.cursor);
    final cursorAxis = Offset(cos(cursorAngle), sin(cursorAngle));
    final inner = center + cursorAxis * (radius - 7);
    final outer = center + cursorAxis * (radius + 7);
    canvas.drawLine(inner, outer, stroke..color = const Color(0xff160f1a));
    canvas.drawLine(
      inner,
      outer,
      stroke
        ..strokeWidth = 2.5
        ..color = OculumLiteGhostPossession._bone,
    );
  }

  @override
  bool shouldRepaint(_PossessionDial oldDelegate) =>
      oldDelegate.status.cursor != status.cursor ||
      oldDelegate.status.windowStart != status.windowStart ||
      oldDelegate.status.windowEnd != status.windowEnd;
}
