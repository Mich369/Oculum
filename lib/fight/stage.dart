import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart'
    show ValueListenable, listEquals, mapEquals;
import '../game/oculum_hp_rules.dart' show oculumMaxCriticalShields;
import 'formation.dart';
import 'package:flutter/material.dart';
import 'motion.dart';
import 'resolution.dart';
import 'settings.dart';
import 'field_ink.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LogicalKeyboardKey;
import 'sound.dart';
import 'element_sound.dart';
import 'finishes.dart';
import 'bezel.dart';
part 'target_group.dart';
part 'field_editor.dart';
part 'field_wash.dart';

const _night = Color(0xff04151d);
const _pale = Color(0xffc7dadc);

class Fighter {
  const Fighter({
    required this.id,
    required this.name,
    required this.team,
    required this.teamName,
    required this.color,
    this.hp,
    this.maxHp,
    this.temporaryHp,
    this.shield,
    int? criticalShields,
    this.oculum,
    this.portrait,
    Alignment? crop,
    Alignment? portraitAlignment,
    this.portraitScale = 1,
    this.art,
    this.canAct = true,
    this.neutral = false,
    this.dead = false,
    this.downed = false,
    this.finalHitId,
    this.condition = '',
    this.ink,
  }) : _criticalShields = criticalShields,
       portraitAlignment = portraitAlignment ?? crop ?? Alignment.center;
  final String id, name, team, teamName, condition;
  final Color color;
  final int? hp, maxHp, temporaryHp, shield, oculum;

  // A missing value is private. Never derive charges from the normal Shield.
  final int? _criticalShields;
  int? get criticalShields =>
      _criticalShields?.clamp(0, oculumMaxCriticalShields);
  final ImageProvider? portrait, art;
  // Only the token uses this framing. The full illustration stays intact.
  final Alignment portraitAlignment;
  final double portraitScale;
  Alignment get crop => portraitAlignment;
  final bool canAct, neutral, dead, downed;
  final String? finalHitId;
  final InkRamp? ink;

  /// A view-only projection. Commands receive the unmodified fighter.
  Fighter dressed(InkRamp? paint) => paint == null
      ? this
      : Fighter(
          id: id,
          name: name,
          team: team,
          teamName: teamName,
          condition: condition,
          hp: hp,
          maxHp: maxHp,
          temporaryHp: temporaryHp,
          shield: shield,
          criticalShields: criticalShields,
          oculum: oculum,
          portrait: portrait,
          art: art,
          portraitAlignment: portraitAlignment,
          portraitScale: portraitScale,
          canAct: canAct,
          neutral: neutral,
          dead: dead,
          downed: downed,
          finalHitId: finalHitId,
          color: paint.caption,
          ink: paint,
        );
}

Widget _text(
  String label,
  double size, [
  Color color = ivory,
  bool serif = false,
  double spacing = 0,
]) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(
    label,
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      inherit: false,
      fontSize: size,
      color: color,
      height: 1.16,
      fontWeight: serif ? FontWeight.w500 : FontWeight.w700,
      fontFamily: serif ? 'serif' : 'Roboto',
      letterSpacing: spacing,
      shadows: const [Shadow(blurRadius: 3, color: Colors.black)],
    ),
  ),
);
Widget _image(
  ImageProvider? src, {
  BoxFit fit = BoxFit.cover,
  Alignment align = Alignment.center,
  Widget? fallback,
}) {
  final alt = fallback ?? const SizedBox.expand();
  return src == null
      ? alt
      : Image(
          image: src,
          fit: fit,
          alignment: align,
          gaplessPlayback: false,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => alt,
        );
}

class _Seal extends CustomClipper<Path> {
  const _Seal(this.sides);
  final int sides;
  @override
  Path getClip(Size s) =>
      polygon(s.center(Offset.zero), s.shortestSide * .5, sides);
  @override
  bool shouldReclip(_Seal old) => old.sides != sides;
}

class _Compass extends CustomPainter {
  const _Compass(this.tint, {this.active = false});
  final Color tint;
  final bool active;
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.shortestSide * .47;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = tint;
    c.drawCircle(o, r * .87, pen);
    for (int i = 0; i < 4; i++) {
      final a = pi * .5 * i;
      c.drawArc(
        Rect.fromCircle(center: o, radius: r),
        a + .08,
        pi * .5 - .16,
        false,
        pen..strokeWidth = active ? 2 : 1,
      );
      c.drawPath(
        polygon(o + Offset.fromDirection(a, r), active ? 3.5 : 5, 4),
        Paint()..color = tint,
      );
      if (!active) {
        final path = Path()..moveTo(o.dx, o.dy);
        for (final d in [-.16, 0, .16]) {
          final p = o + Offset.fromDirection(a + d, r * (d == 0 ? 0.86 : .22));
          path.lineTo(p.dx, p.dy);
        }
        c.drawPath(path..close(), pen);
      }
    }
    for (int j = 0; j < 64; j++) {
      final n = Offset.fromDirection(j * pi / 32);
      c.drawLine(
        o + n * r * (j % 4 == 0 ? 0.9 : .935),
        o + n * r * .96,
        pen..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_Compass old) => old.tint != tint || old.active != active;
}

class _FormationLines extends CustomPainter {
  const _FormationLines(this.corners, this.colors);
  final List<Offset> corners;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    for (final i in [0, 1, 2]) {
      final j = (i + 1) % 3;
      final a = corners[i], b = corners[j];
      final edge = b - a;
      if (edge.distance < 1) continue;
      final mid = a + edge * .5;
      final ink = Paint()
        ..shader = ui.Gradient.linear(
          a,
          b,
          [
            alpha(colors[i], .09),
            alpha(colors[i], .47),
            alpha(gold, .28),
            alpha(colors[j], .47),
            alpha(colors[j], .09),
          ],
          [0, .32, .5, .68, 1],
        )
        ..strokeWidth = 1;
      canvas.drawLine(a, b, ink);
      final n = Offset.fromDirection(edge.direction + pi / 2, 3);
      canvas.drawLine(
        a + edge * .27 + n,
        b - edge * .27 + n,
        ink..strokeWidth = .5,
      );
      canvas.drawPath(
        polygon(mid, 4, 4, spin: edge.direction),
        Paint()..color = alpha(gold, .78),
      );
      canvas.drawPath(
        polygon(mid, 7, 4, spin: edge.direction),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = alpha(gold, .45),
      );
    }
  }

  @override
  bool shouldRepaint(_FormationLines old) =>
      !listEquals(old.corners, corners) || !listEquals(old.colors, colors);
}

Widget _banner(
  Fighter first,
  Rect rect,
  bool own,
  bool compact,
  ValueChanged<String>? edit,
) {
  final text = first.teamName.toUpperCase();
  final tint = first.color;
  return Positioned.fromRect(
    rect: rect,
    child: InkWell(
      key: ValueKey('eiva_team_${first.team}'),
      onTap: edit == null ? null : () => edit(first.team),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          constraints: BoxConstraints(
            maxWidth: min(rect.width, compact ? 210 : 320),
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                alpha(_night, .88),
                alpha(_night, .88),
                Colors.transparent,
              ],
              stops: const [0, .16, .84, 1],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (edit != null && rect.width >= 125)
                Icon(
                  Icons.palette_outlined,
                  size: compact ? 11 : 14,
                  color: tint,
                ),
              for (final left in [true, false]) ...[
                if (!left)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Tooltip(
                        message: edit == null
                            ? first.teamName
                            : '${first.teamName} · Colori solo per te',
                        child: own && rect.width > 215 && text.length <= 12
                            ? _text(
                                '$text  ·  LA TUA SQUADRA',
                                compact ? 10 : 13,
                                tint,
                                false,
                                1.3,
                              )
                            : Text(
                                text,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  inherit: false,
                                  height: 1.16,
                                  fontFamily: 'Roboto',
                                  fontWeight: FontWeight.w700,
                                  fontSize: compact ? 10 : 13,
                                  color: tint,
                                  letterSpacing: text.length > 10 ? .4 : 1.3,
                                  shadows: const [
                                    Shadow(blurRadius: 3, color: Colors.black),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                Container(
                  width: min(rect.width * .09, compact ? 17.0 : 36.0),
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [alpha(tint, 0), tint],
                      begin: left
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      end: left ? Alignment.centerRight : Alignment.centerLeft,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

// The three small heraldic shields have a dark outline on light and dark
// team gradients. These are painted once per count or size, with no ticker.
class _CriticalCrests extends CustomPainter {
  const _CriticalCrests(this.count);
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width;
    if (unit <= 0 || count == 0) return;
    final path = Path()
      ..moveTo(0, -.38)
      ..lineTo(.43, -.5)
      ..lineTo(.4, .05)
      ..quadraticBezierTo(.36, .34, 0, .54)
      ..quadraticBezierTo(-.36, .34, -.4, .05)
      ..lineTo(-.43, -.5)
      ..close();
    final facet = Path()
      ..moveTo(0, -.23)
      ..lineTo(.295, -.312)
      ..lineTo(.27, .04)
      ..quadraticBezierTo(.24, .24, 0, .37)
      ..close();
    final outline = Paint()
      ..color = _night
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = max(.19, 1.22 / unit);
    final face = Paint()..color = const Color(0xffffe8a7);
    final shadow = Paint()..color = const Color(0xffac591c);
    canvas.save();
    canvas.translate(unit / 2, size.height / 2 - (count - 1) * .63 * unit);
    canvas.scale(unit);
    for (var i = 0; i < count; i++) {
      canvas.drawPath(path, outline);
      canvas.drawPath(path, face);
      canvas.drawPath(facet, shadow);
      canvas.translate(0, 1.26);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CriticalCrests oldDelegate) => count != oldDelegate.count;
}

class _Token extends StatelessWidget {
  const _Token(
    this.actor,
    this.r,
    this.active,
    this.focus,
    this.labels,
    this.plate,
    this.editing,
    this.snapshots,
  );
  final SnapshotController? snapshots;
  final double plate;
  final Fighter actor;
  final double r;
  final bool active, focus, labels, editing;
  Widget _portrait() {
    final color = actor.color;
    const shape = _Seal(6);
    Widget framed(Widget image) => ClipPath(
      clipper: shape,
      child: CustomPaint(
        foregroundPainter: TokenBezel(
          actor.ink?.first ?? color,
          ink: actor.ink,
        ),
        child: Padding(
          padding: EdgeInsets.all(max(2, r * (actor.ink == null ? .07 : .098))),
          child: ClipPath(
            clipper: shape,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: _night, child: image),
                if (!actor.canAct && !actor.dead)
                  const ColoredBox(color: Color(0x9503141a)),
              ],
            ),
          ),
        ),
      ),
    );
    final fallback = Center(
      child: _text(
        actor.name.isEmpty ? '?' : actor.name.characters.first,
        r * .88,
        color,
        true,
      ),
    );
    final portrait = actor.portrait, controller = snapshots;
    final alignment = actor.portraitAlignment;
    final scale = actor.portraitScale.isFinite && actor.portraitScale > 1
        ? actor.portraitScale
        : 1.0;
    if (portrait == null || (controller == null && scale == 1)) {
      return framed(_image(portrait, align: alignment, fallback: fallback));
    }
    // Snapshot only a decoded still. The image stream, action indicator,
    // tap area, status, labels and all motion stay outside the texture.
    return Image(
      // Re-enabling motion can replay the same still as frame 1. Start
      // counting afresh when entering the cache, preserving animated frames.
      key: controller == null ? null : const ValueKey('portrait-cache'),
      image: portrait,
      fit: BoxFit.cover,
      alignment: alignment,
      filterQuality: FilterQuality.medium,
      frameBuilder: (_, child, frame, _) {
        // Share the cover anchor with the zoom. Apply it inside the clip so
        // the bezel, fallback initial and snapshot budget keep their size.
        final face = framed(
          scale == 1 || frame == null
              ? child
              : Transform.scale(
                  scale: scale,
                  alignment: alignment,
                  child: child,
                ),
        );
        if (controller == null || frame != 0) return face;
        return SnapshotWidget(
          key: ValueKey((
            portrait,
            alignment,
            scale,
            color,
            actor.ink,
            actor.canAct,
            actor.dead,
          )),
          controller: controller,
          autoresize: true,
          mode: SnapshotMode.permissive,
          child: face,
        );
      },
      errorBuilder: (_, _, _) => framed(fallback),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = actor.color;
    final hp = actor.hp;
    final pct = hp != null && (actor.maxHp ?? 0) > 0
        ? unit(hp / actor.maxHp!)
        : null;
    final count = [
      if (hp != null) '$hp PV',
      if ((actor.temporaryHp ?? 0) > 0) '${actor.temporaryHp} PV temporanei',
      if ((actor.shield ?? 0) > 0) 'Scudo ${actor.shield}',
      if ((actor.criticalShields ?? 0) > 0)
        'Scudi critici ${actor.criticalShields} di $oculumMaxCriticalShields',
      if ((actor.oculum ?? 0) > 0) 'Scudo Oculum ${actor.oculum}',
      if (actor.condition.isNotEmpty) actor.condition,
    ];
    return Semantics(
      label: [
        actor.name,
        actor.teamName,
        if (active) 'Turno attuale',
        ...count,
      ].join(', '),
      button: true,
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (!labels) ...[
              if (!actor.dead && (active || focus))
                SizedBox.square(
                  dimension: r * 2.39,
                  child: CustomPaint(
                    painter: _Compass(active ? gold : color, active: true),
                  ),
                ),
              SizedBox.square(dimension: r * 2, child: _portrait()),
              if (!actor.dead && (actor.criticalShields ?? 0) > 0 && r >= 12)
                Positioned(
                  // Anchor to the left metal edge, clear of the face, result
                  // and name. The still portrait can stay in its cache.
                  left: r * .39 - min(r * .16, 9.0),
                  top: r * .38,
                  child: IgnorePointer(
                    child: CustomPaint(
                      key: ValueKey(('eiva_critical', actor.id)),
                      painter: _CriticalCrests(actor.criticalShields!),
                      size: Size(min(r * .32, 18.0), r * 1.24),
                    ),
                  ),
                ),
            ],
            if (labels)
              Positioned(
                top: r * (1 + plate),
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      height: r * .46,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: alpha(_night, .96),
                        border: Border.all(
                          color: active ? gold : alpha(color, .55),
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: _text(actor.name, r * .31, active ? gold : ivory),
                    ),
                    if (pct != null)
                      LinearProgressIndicator(
                        value: pct,
                        minHeight: max(2, r * .066),
                        color: color,
                        backgroundColor: _night,
                      ),
                    if (count.isNotEmpty && (!editing || r >= 22))
                      Container(
                        color: alpha(_night, .91),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 1,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hp != null)
                                _text('$hp PV', max(10, r * .227)),
                              if ((actor.temporaryHp ?? 0) > 0)
                                _text(
                                  '   +${actor.temporaryHp} temp.',
                                  max(10, r * .227),
                                  gold,
                                ),
                              if ((actor.shield ?? 0) > 0)
                                _text(
                                  '   S ${actor.shield}',
                                  max(10, r * .227),
                                  cyan,
                                ),
                              if ((actor.oculum ?? 0) > 0)
                                _text(
                                  '   SO ${actor.oculum}',
                                  max(10, r * .227),
                                  purple,
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (actor.condition.isNotEmpty)
                      Container(
                        color: _night,
                        child: _text(actor.condition, 11, gold),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Manifest extends StatelessWidget {
  const _Manifest(this.actor, this.beat, this.u);
  final Fighter actor;
  final FightBeat beat;
  final double u;
  @override
  Widget build(BuildContext context) {
    final t = unit(u * 6) * unit((1 - u) * 5);
    final color = beat.kind == Strike.rebirth ? gold : actor.color;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (_, box) {
          final w = box.maxWidth, h = box.maxHeight, small = w < 600;
          final height = min(h * .9, w * (small ? 1.03 : .32));
          return ColoredBox(
            color: alpha(_night, .72 * t),
            child: Center(
              child: Transform.translate(
                offset: Offset(w * (1 - t) * .36, 0),
                child: Opacity(
                  opacity: t,
                  child: Transform.rotate(
                    angle: -.045,
                    child: Container(
                      clipBehavior: Clip.hardEdge,
                      decoration: BoxDecoration(
                        color: _night,
                        border: Border(
                          top: BorderSide(color: color, width: 2),
                          bottom: const BorderSide(color: gold, width: 2),
                        ),
                      ),
                      height: height,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            top: 0,
                            bottom: 0,
                            right: -w * .07 + u * w * .06,
                            width: small ? w : w * .67,
                            child: Transform.scale(
                              scale: 1.02 + .1 * u,
                              child: _image(actor.art ?? actor.portrait),
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: small
                                    ? Alignment.bottomCenter
                                    : Alignment.centerLeft,
                                end: small
                                    ? Alignment.topCenter
                                    : Alignment.centerRight,
                                colors: [
                                  _night,
                                  alpha(_night, .88),
                                  alpha(_night, .07),
                                ],
                                stops: const [0, .33, .79],
                              ),
                            ),
                          ),
                          CustomPaint(painter: _Rush(color, u)),
                          Align(
                            alignment: small
                                ? const Alignment(0, .82)
                                : const Alignment(-.83, 0),
                            child: FractionallySizedBox(
                              widthFactor: small ? 0.89 : .51,
                              child: Transform.rotate(
                                angle: .045,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _text(
                                      beat.kind.title.toUpperCase(),
                                      small ? 13 : 19,
                                      gold,
                                      false,
                                      4,
                                    ),
                                    SizedBox(height: height * .04),
                                    _text(
                                      actor.name.toUpperCase(),
                                      small ? 27 : 46,
                                      ivory,
                                      true,
                                      1.3,
                                    ),
                                    SizedBox(height: height * .045),
                                    _text(beat.title, small ? 20 : 30, color),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Rush extends CustomPainter {
  const _Rush(this.color, this.u);
  final Color color;
  final double u;
  @override
  void paint(Canvas c, Size s) {
    for (int i = 0; i < 36; i++) {
      final x = s.width * ((seed(i) + u * (.56 + seed(i + 8))) % 1),
          y = s.height * seed(i + 61);
      c.drawLine(
        Offset(x, y),
        Offset(x - s.width * seed(i) * .19, y),
        Paint()
          ..strokeWidth = 1 + seed(i + 8)
          ..color = alpha(i % 4 == 0 ? color : ivory, .28 * seed(i + 44)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rush old) => u != old.u;
}

typedef SoundCue = ({int at, String file});
List<SoundCue> soundCues(FightBeat beat) {
  final at = beat.impact;
  return [
    (at: beat.lead > 0 ? 0 : 185, file: beat.kind.name),
    if (beat.lead > 0 && beat.from != beat.to)
      (at: beat.lead + 160, file: 'beam'),
    if (elementSound(fightElement(beat)) case final String fx)
      (at: beat.lead + 250, file: fx),
    for (final (i, w) in beat.wards.indexed) ...[
      (at: at + i * 440, file: w.purple ? 'ward' : 'shield'),
      if (w.broken)
        (at: at + i * 440 + 218, file: w.purple ? 'break' : 'shatter'),
    ],
    if (beat.hp + beat.temp > 0)
      (at: at + beat.wards.length * 440, file: 'hit'),
    if ([
      Contact.dodge,
      Contact.parry,
      Contact.resist,
      Contact.miss,
    ].contains(beat.contact))
      (
        at: at - (beat.contact == Contact.dodge ? 175 : 0),
        file: beat.contact.name,
      ),
  ];
}

class EivaStage extends StatefulWidget {
  const EivaStage({
    super.key,
    required this.actors,
    required this.active,
    required this.round,
    required this.events,
    required this.onTap,
    this.viewerTeam,
    this.formationOrder = const {},
    this.backdrop,
    this.monster,
    this.setBackdrop,
    this.actions,
    this.title = 'Oculum',
    this.demo = false,
    this.graphics,
    this.previewSettings,
    this.inkScope = 'guest',
    this.teamInkKey,
    this.viewIsCurrent,
    this.openEditor = false,
    this.reactionDue = false,
    this.rollLink,
    this.onCue,
  });
  final List<Fighter> actors;
  final String active, title;
  final String? viewerTeam;

  /// Optional placement within a team. Never used to determine turn order.
  final Map<String, int> formationOrder;
  final int round;
  final List<FightBeat> events;
  final ValueChanged<Fighter> onTap;
  final ImageProvider? backdrop, monster;
  final VoidCallback? setBackdrop;
  final Widget? actions;
  final bool demo;
  final ValueListenable<bool>? graphics;

  /// Opaque, local-only keys, independent of turn order and display names.
  final String inkScope;
  final String Function(String)? teamInkKey;
  final bool Function()? viewIsCurrent;
  final bool openEditor, reactionDue;
  final LayerLink? rollLink;

  /// Isolated benchmark and colour sample. No storage or audio backend.
  final FightSettings? previewSettings;
  final ValueChanged<String>? onCue;
  @override
  State<EivaStage> createState() => _EivaState();
}

class _Shot {
  _Shot(this.beat, this.clock, this.start, this.launch);
  final bool launch;
  final FightBeat beat;
  final AnimationController clock;
  final int start;
  double get ms => start + (beat.length - start) * clock.value;
  double get speed => (beat.length - start) / clock.duration!.inMilliseconds;
  late final cues = soundCues(beat)..removeWhere((c) => c.at < start);
}

class _EivaState extends State<EivaStage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final _portraits = SnapshotController(allowSnapshotting: true);
  final _ledger = FightLedger();
  final _shots = <_Shot>[];
  final _embers =
      <String, ({FightBeat beat, AnimationController clock, double speed})>{};
  FightSettings get prefs => widget.previewSettings ?? fightSettings;
  final _sound = FightSound();
  FieldInk? _draft;
  bool _original = false;
  FightPanels _settingsPanels = FightPanels();
  String? _selected;
  String _teamKey(String id) => widget.teamInkKey?.call(id) ?? id;

  void _startEditor() {
    _panel = null;
    _original = false;
    _draft = prefs.look(widget.inkScope);
    _selected =
        widget.actors
            .where((a) => a.team == widget.viewerTeam)
            .firstOrNull
            ?.team ??
        widget.actors.firstOrNull?.team;
  }

  Future<void> _openEditor([String? initialTeam]) async {
    final panels = _settingsPanels;
    if (widget.previewSettings == null) await prefs.load();
    if (!mounted || panels.closed || widget.viewIsCurrent?.call() == false) {
      return;
    }
    // Even a Master editing via a banner is only changing their own view.
    // The shared team manager is a separate, explicitly labelled action.
    if (initialTeam != null &&
        !widget.actors.any((a) => a.team == initialTeam)) {
      return;
    }
    setState(() {
      if (_draft == null) _startEditor();
      if (initialTeam != null) _selected = initialTeam;
    });
  }

  void _closeEditor({bool save = false}) {
    final ink = _draft;
    if (ink == null || !mounted) return;
    setState(() {
      _draft = null;
      _original = false;
      _selected = null;
    });
    if (save && widget.viewIsCurrent?.call() != false) {
      prefs.setLook(
        widget.inkScope,
        ink,
        inMemory: widget.previewSettings != null,
      );
    }
  }

  void _selectTeam(String id) => setState(() => _selected = id);

  void _choose(Fighter actor) {
    if (_draft != null) {
      _selectTeam(actor.team);
      return;
    }
    final original = widget.actors.where((a) => a.id == actor.id).firstOrNull;
    if (original != null) widget.onTap(original);
  }

  final _audible = <String, (String, String)>{};
  final _falls = <String, FinishRun>{};
  final _retired = <String>{};
  final _pending = <String>{};
  final _begun = <(String, String, bool)>{};
  final _struck = <(String, String, String, int), Duration>{};
  (String, String)? _panel;
  static const _activeLimit = 18;

  bool _begin(FightBeat beat) {
    if (beat.groupId.isEmpty) return true;
    final first = _begun.add((beat.from, beat.groupId, beat.pending));
    if (_begun.length > 256) _begun.remove(_begun.first);
    return first;
  }

  void _emit(SoundCue cue, FightBeat beat) {
    if (beat.groupId.isNotEmpty) {
      // Combine coincident identical voices. A late reply or another kind
      // of defence is still heard, even when it consumes no extra action.
      final now = WidgetsBinding.instance.currentFrameTimeStamp;
      final key = (beat.from, beat.groupId, cue.file, cue.at);
      final previous = _struck[key];
      final attack = cue.at < beat.impact && cue.file != 'dodge';
      if (previous != null &&
          (attack || (now - previous).inMilliseconds.abs() < 95)) {
        return;
      }
      _struck[key] = now;
      if (_struck.length > 512) _struck.remove(_struck.keys.first);
    }
    _cue(cue.file, beat);
  }

  FightBeat? _last;
  bool motion = true;
  bool _onStage = true;
  bool _foreground = true;
  bool get _present => _onStage && _foreground;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_foreground == active) return;
    _foreground = active;
    if (!active && mounted) setState(_clear);
  }

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    _ledger.diff(widget.events);
    widget.graphics?.addListener(_refresh);
    prefs.addListener(_refresh);
    if (widget.previewSettings == null) prefs.load();
    if (widget.openEditor && widget.previewSettings != null) _startEditor();
  }

  void _refresh() {
    if (mounted) {
      setState(() {
        if (!prefs.motion || widget.graphics?.value == false) _clear();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    motion = !MediaQuery.disableAnimationsOf(context);
    _onStage = TickerMode.valuesOf(context).enabled;
    _sound.setVisible(_onStage);
    if (!motion || !_present) _clear();
  }

  void _cue(String file, [FightBeat? event, String? fallenId]) {
    if (!_present || (widget.previewSettings != null && widget.onCue == null)) {
      return;
    }
    if (widget.onCue != null) {
      widget.onCue!(file);
    } else {
      final id = fallenId == null ? event?.id : 'death:$fallenId';
      if (id != null) {
        _audible.remove(id);
        _audible[id] = (event?.from ?? fallenId!, event?.to ?? fallenId!);
        if (_audible.length > 4) _audible.remove(_audible.keys.first);
      }
      _sound.play(file, eventId: id);
    }
  }

  @override
  void didUpdateWidget(EivaStage old) {
    super.didUpdateWidget(old);
    if (widget.inkScope != old.inkScope ||
        widget.previewSettings != old.previewSettings) {
      _settingsPanels.close();
      _settingsPanels = FightPanels();
      _draft = null;
      _original = false;
      _selected = null;
    } else if (_selected != null &&
        !widget.actors.any((a) => a.team == _selected)) {
      _selected = null;
    }
    if (widget.previewSettings != old.previewSettings) {
      (old.previewSettings ?? fightSettings).removeListener(_refresh);
      prefs.addListener(_refresh);
      _clear();
      if (widget.previewSettings == null) prefs.load();
    }
    if (widget.graphics != old.graphics) {
      old.graphics?.removeListener(_refresh);
      widget.graphics?.addListener(_refresh);
      if (widget.graphics?.value == false) _clear();
    }
    final ids = widget.actors.map((a) => a.id).toSet();
    if (old.active != widget.active && ids.contains(widget.active)) {
      _cue('turn');
    }
    bool visible(FightBeat b) => ids.contains(b.from) && ids.contains(b.to);
    final focus = _last;
    if (focus != null && !visible(focus)) {
      _last = widget.events.reversed
          .where((b) => visible(b) && b.sharesCast(focus))
          .firstOrNull;
      if (_last == null) _panel = null;
    }
    _audible.removeWhere((key, pair) {
      if (ids.contains(pair.$1) && ids.contains(pair.$2)) return false;
      _sound.stopEffects(eventId: key);
      return true;
    });
    for (final s in _shots.where((s) => !visible(s.beat)).toList()) {
      _drop(s);
    }
    if (_embers.isNotEmpty) {
      for (final e in _embers.values.toList()) {
        if (!visible(e.beat)) _endEmbers(e.beat.from);
      }
    }
    if (_shots.isNotEmpty) _last = _shots.last.beat;
    final fresh = _ledger.diff(widget.events).where(visible).toList();
    final sounds = <(String, String, String)>{};
    for (final beat in fresh.skip(max(0, fresh.length - _activeLimit))) {
      if (_panel != (beat.from, beat.groupId)) _panel = null;
      _last = beat;
      final prior = _shots.where((s) => s.beat.id == beat.id).firstOrNull;
      final resume = _pending.remove(beat.id);
      final start = resume
          ? min(beat.lead + 300, prior?.ms.toInt() ?? beat.lead + 300)
          : 0;
      if (prior != null) _drop(prior);
      if (beat.pending) {
        _pending.add(beat.id);
        if (_pending.length > 512) _pending.remove(_pending.first);
      }
      if (!_present ||
          widget.graphics?.value == false ||
          !prefs.motion ||
          !motion) {
        if (!beat.pending) {
          final file = soundCues(beat).last.file;
          if (beat.groupId.isEmpty ||
              sounds.add((beat.from, beat.groupId, file))) {
            _cue(file, beat);
          }
        }
        continue;
      }
      if (_shots.length >= _activeLimit) _drop(_shots.first);
      final clock = AnimationController(
        vsync: this,
        duration: Duration(
          milliseconds: ((beat.length - start) / prefs.speed).round(),
        ),
      );
      final s = _Shot(beat, clock, start, _begin(beat));
      _shots.add(s);
      if (s.launch) _trackEmbers(s);
      clock.addListener(() {
        while (s.cues.isNotEmpty && s.cues.first.at <= s.ms) {
          _emit(s.cues.removeAt(0), s.beat);
        }
      });
      clock.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() {
            _drop(s);
            if (_shots.isNotEmpty) _last = _shots.last.beat;
          });
        }
      });
      clock.forward();
    }
    _changesOfLife(old, visible);
  }

  // Death is a distinct, authoritative transition. A delayed confirmation
  // must never replay the attack or spend dice, turns or shields a second time.
  void _changesOfLife(EivaStage old, bool Function(FightBeat) visible) {
    final prior = {for (final actor in old.actors) actor.id: actor};
    final dead = {
      for (final actor in widget.actors)
        if (actor.dead) actor.id,
    };
    for (final id in _falls.keys.toList()) {
      if (!dead.contains(id)) _endFall(id);
    }
    for (final actor in widget.actors) {
      final before = prior[actor.id];
      if (before == null) continue;
      if (!actor.dead) {
        if (before.dead || (before.downed && !actor.downed)) {
          _sound.stopEffects(eventId: 'death:${actor.id}');
          for (final b in old.events) {
            if (b.to == actor.id && b.downedByHit) _retired.add(b.id);
          }
          if (before.finalHitId != null) _retired.add(before.finalHitId!);
          while (_retired.length > 512) {
            _retired.remove(_retired.first);
          }
        }
        continue;
      }
      if (before.dead) continue;
      final id = actor.id;
      final event = widget.events.reversed
          .where(
            (b) =>
                b.id == actor.finalHitId &&
                b.to == id &&
                b.downedByHit &&
                !_retired.contains(b.id) &&
                visible(b) &&
                b.hp > 0 &&
                (b.contact == Contact.hit || b.contact == Contact.reduced),
          )
          .firstOrNull;
      final kind = finishKind(event);
      if (!_present ||
          widget.graphics?.value == false ||
          !prefs.motion ||
          !motion) {
        _cue(kind.cue, event, id);
        continue;
      }
      if (_falls.length >= 6) _endFall(_falls.keys.first);
      final shot = _shots.reversed
          .where(
            (s) =>
                s.beat.to == id &&
                s.beat.downedByHit &&
                (event == null || s.beat.id == event.id),
          )
          .firstOrNull;
      final delay = shot == null
          ? 0
          : max(
              0,
              (shot.beat.impact + shot.beat.wards.length * 440 + 118 - shot.ms)
                  .round(),
            );
      final clock = AnimationController(
        vsync: this,
        duration: Duration(
          milliseconds: ((delay + FinishRun.span) / prefs.speed).round(),
        ),
      );
      final fall = FinishRun(clock, delay, kind, event);
      _falls[id] = fall;
      bool played = false;
      clock.addListener(() {
        if (!played && fall.progress >= 0) {
          played = true;
          _cue(kind.cue, event, id);
        }
      });
      clock.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _endFall(id));
        }
      });
      clock.forward();
    }
    for (final entry in _falls.entries.toList()) {
      final event = entry.value.event;
      if (event != null && !visible(event)) _endFall(entry.key);
    }
  }

  void _endFall(String id) {
    _falls.remove(id)?.clock.dispose();
  }

  // A pending cast normally leaves the stage at 300 ms. Its extra
  // brush frames are decoration only, never a projectile or a longer
  // wait for the defence. A receipt immediately replaces this tail.
  void _trackEmbers(_Shot s) {
    final b = s.beat;
    _endEmbers(b.from);
    if (!b.pending || fightElement(b) != 'fuoco') return;
    if (_embers.length >= _activeLimit) _endEmbers(_embers.keys.first);
    final clock = AnimationController(
      vsync: this,
      duration: s.clock.duration! + FlightPainter.fireExtra,
    );
    _embers[b.from] = (beat: b, clock: clock, speed: s.speed);
    clock.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _endEmbers(b.from));
      }
    });
    clock.forward();
  }

  void _endEmbers(String id) {
    _embers.remove(id)?.clock.dispose();
  }

  void _drop(_Shot s) {
    if (!s.clock.isCompleted && _embers[s.beat.from]?.beat == s.beat) {
      _endEmbers(s.beat.from);
    }
    _shots.remove(s);
    s.clock.dispose();
  }

  void _clear() {
    _sound.stopEffects();
    _audible.clear();
    for (final id in _embers.keys.toList()) {
      _endEmbers(id);
    }
    for (final id in _falls.keys.toList()) {
      _endFall(id);
    }
    while (_shots.isNotEmpty) {
      _drop(_shots.last);
    }
  }

  @override
  void dispose() {
    _portraits.dispose();
    _settingsPanels.close();
    WidgetsBinding.instance.removeObserver(this);
    widget.graphics?.removeListener(_refresh);
    prefs.removeListener(_refresh);
    _clear();
    _sound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = _draft != null;
    final personal = _draft ?? prefs.look(widget.inkScope);
    final look = editing && _original ? const FieldInk() : personal;
    final mode = look.source ?? prefs.field;
    final image = switch (mode) {
      'colour' => null,
      'monster' => widget.monster ?? widget.backdrop,
      _ => widget.backdrop ?? widget.monster,
    };
    final actors = {
      for (final a in widget.actors)
        a.id: look.teams.isEmpty ? a : a.dressed(look.teams[_teamKey(a.team)]),
    };
    final teams = <String, List<Fighter>>{};
    for (final a in actors.values) {
      teams.putIfAbsent(a.team, () => []).add(a);
    }
    if (widget.formationOrder.isNotEmpty) {
      final fallback = {for (final (i, id) in actors.keys.indexed) id: i};
      for (final side in teams.values) {
        side.sort((a, b) {
          final first = widget.formationOrder[a.id];
          final second = widget.formationOrder[b.id];
          if (first == null && second != null) return 1;
          if (first != null && second == null) return -1;
          final rank = (first ?? 0).compareTo(second ?? 0);
          return rank != 0 ? rank : fallback[a.id]!.compareTo(fallback[b.id]!);
        });
      }
    }
    final active = actors[widget.active];
    final order = actors.values.where((a) => a.canAct || a == active).toList();
    final turn = order.indexOf(
      active ??
          const Fighter(id: '', name: '', team: '', teamName: '', color: gold),
    );
    Fighter? near(int d) =>
        turn < 0 || order.length < 2 ? null : order[(turn + d) % order.length];
    final shot = _shots.lastOrNull;
    final last = shot?.beat ?? _last;
    final hasEffects = shot != null || _falls.isNotEmpty;
    final group = _TargetGroup.read(last, widget.events, actors);
    final sides = teams.values.toList();
    int priority(Fighter a) {
      // A neutral viewer has the same left flank as any other team.
      if (a.team == widget.viewerTeam) return 0;
      return a.neutral ? 2 : 1;
    }

    // Keep the triangle stable through initiative changes and reactions.
    if (sides.length >= 3 || widget.viewerTeam != null) {
      sides.sort((a, b) {
        final rank = priority(a.first).compareTo(priority(b.first));
        return rank != 0 ? rank : a.first.team.compareTo(b.first.team);
      });
    }
    final glass = alpha(_night, .88);
    final board = Material(
      color: _night,
      child: Listener(
        onPointerDown: (_) {
          if (widget.onCue == null && widget.previewSettings == null) {
            _sound.enable();
          }
        },
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth, h = box.maxHeight, phone = w < 640;
                  final tiny = h < 485;
                  final clean = editing && (h < 480 || w < 600);
                  final head = clean
                      ? 0.0
                      : min(
                          h * .24,
                          tiny
                              ? 61.0
                              : phone
                              ? 106.0
                              : 90.0,
                        );
                  final foot = editing && widget.rollLink == null
                      ? 0.0
                      : min(
                          h * .27,
                          tiny
                              ? 64.0
                              : phone
                              ? 139.0
                              : 110.0,
                        );
                  final field = h - head - foot;
                  final hasThird = sides.length >= 3;
                  final strip =
                      !hasThird &&
                          (!widget.demo || editing || widget.openEditor) &&
                          sides.isNotEmpty
                      ? min(field * .12, phone ? 25.0 : 28.0)
                      : 0.0;
                  final formation = FightFormation(
                    field: Rect.fromLTWH(0, head + strip, w, field - strip),
                    groups: [
                      for (final group in sides) [for (final f in group) f.id],
                    ],
                    compact: phone,
                  );
                  final positions = formation.centers;
                  final radii = formation.radii;
                  final tint = active?.color ?? gold;
                  final middle = Offset(w * .5, head + field * .5);
                  final dial = min(field * .81, w * (phone ? 0.85 : .368));
                  final card = Rect.fromCenter(
                    center: middle,
                    width: w * (phone ? .36 : .20),
                    height: min(
                      field * (hasThird ? .20 : .26),
                      phone ? 96 : 122,
                    ),
                  );
                  final fan = group?.focus(positions);
                  final geometry = <_Shot, ImpactGeometry>{};
                  final playing = {for (final s in _shots) s.beat.id: s};
                  final sources = <String, _Shot>{};
                  final tracks = <String, List<_Shot>>{};
                  for (final s in _shots) {
                    final b = s.beat;
                    final from = positions[b.from]!, to = positions[b.to]!;
                    final delta = to - from;
                    final normal = delta.distance < 1
                        ? Offset.zero
                        : delta / delta.distance;
                    final direction =
                        fan != null && last != null && b.sharesCast(last)
                        ? fan
                        : normal;
                    geometry[s] = ImpactGeometry(
                      from,
                      to,
                      radii[b.to]!,
                      sourceRadius: radii[b.from]!,
                      focus: direction,
                      evade: b.contact == Contact.dodge
                          ? formation.evade(b.from, b.to, card)
                          : null,
                      advance: formation.runway(b.from, direction, card),
                      pullback: formation.runway(b.from, -direction, card),
                      recoil: formation.runway(
                        b.to,
                        normal,
                        card,
                        names: false,
                      ),
                    );
                    if (s.launch) sources[b.from] = s;
                    if (!b.pending) {
                      (tracks[b.from] ??= []).add(s);
                      if (b.to != b.from) (tracks[b.to] ??= []).add(s);
                    }
                  }
                  // One pose per participant, shared by every projectile. A
                  // simultaneous fan of rays must not pull the caster apart.
                  final light = prefs.detail == Detail.light;
                  final pixelRatio = MediaQuery.devicePixelRatioOf(context);
                  final cacheFaces =
                      light &&
                      !editing &&
                      motion &&
                      prefs.motion &&
                      widget.graphics?.value != false;
                  // Each face fits a 512 px square. Splitting the pixel
                  // budget across the roster caps live RGBA content at
                  // 4 MiB per board, even on high-density screens.
                  bool canCache(double radius) {
                    if (!cacheFaces) return false;
                    final side = (2 * radius * pixelRatio).ceil();
                    return side <= 512 &&
                        side * side * actors.length <= 1024 * 1024;
                  }

                  TokenPose pose(String id) {
                    final list = tracks[id];
                    if (list == null) return TokenPose.still;
                    for (final s in list.reversed) {
                      if (s.beat.to != id) continue;
                      final response = geometry[s]!.response(
                        s.beat,
                        s.ms,
                        light: light,
                      );
                      if (response != TokenPose.still) return response;
                    }
                    final source = sources[id];
                    return source == null
                        ? TokenPose.still
                        : geometry[source]!.launch(
                            source.beat,
                            source.ms,
                            light: light,
                          );
                  }

                  Widget actorToken(Fighter a, {bool labels = false}) {
                    final p = positions[a.id]!, r = radii[a.id]!;
                    final focused =
                        group?.recipients.containsKey(a.id) ??
                        (last?.to == a.id);
                    final duelling = sides.length == 2 && actors.length == 2;
                    final plate = duelling && r >= 24
                        ? ((h - foot - p.dy) / r -
                                  1.02 -
                                  (a.condition.isEmpty ? 0 : .3))
                              .clamp(.72, 1.49)
                        : .72;
                    final token = RepaintBoundary(
                      child: _Token(
                        a,
                        r,
                        a == active,
                        focused,
                        labels,
                        plate,
                        editing,
                        !labels && canCache(r) ? _portraits : null,
                      ),
                    );
                    Widget item = labels
                        ? IgnorePointer(child: ExcludeSemantics(child: token))
                        : GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _choose(a),
                            child: a.dead
                                ? Semantics(
                                    button: true,
                                    label: '${a.name}, ${a.teamName}, Morto',
                                    child: FallenToken(
                                      run: _falls[a.id],
                                      bearing:
                                          (p -
                                                  (positions[_falls[a.id]
                                                          ?.event
                                                          ?.from] ??
                                                      p))
                                              .direction,
                                      radius: r,
                                      tint: a.color,
                                      detail: prefs.detail,
                                      child: token,
                                    ),
                                  )
                                : token,
                          );
                    final track = tracks[a.id];
                    if (track != null) {
                      final extent = max(0.0, min(84.0, r * 1.32));
                      // The enlarged hit-test parent defers to the actual
                      // token. It never steals taps from a neighbour.
                      final moving = AnimatedBuilder(
                        animation: track.length == 1
                            ? track.first.clock
                            : Listenable.merge([
                                for (final s in track) s.clock,
                              ]),
                        child: item,
                        builder: (_, child) {
                          final frame = pose(a.id);
                          final offset = labels ? frame.label : frame.shift;
                          final matrix = Matrix4.translationValues(
                            offset.dx,
                            offset.dy,
                            0,
                          );
                          if (!labels &&
                              (frame.tilt != 0 || frame.squeeze != 0)) {
                            matrix
                              ..rotateZ(frame.tilt)
                              ..scaleByDouble(
                                1 + frame.squeeze,
                                1 - frame.squeeze,
                                1,
                                1,
                              );
                          }
                          return Transform(
                            key: ValueKey((
                              labels ? 'plate-motion' : 'token-motion',
                              a.id,
                            )),
                            alignment: Alignment.center,
                            transform: matrix,
                            child: child,
                          );
                        },
                      );
                      return Positioned(
                        key: labels
                            ? ValueKey(('label', a.id))
                            : ValueKey(a.id),
                        left: p.dx - r * 1.26 - extent,
                        top: p.dy - r - extent,
                        width: r * 2.52 + extent * 2,
                        height: 2 * r + extent * 2,
                        child: Padding(
                          padding: EdgeInsets.all(extent),
                          child: moving,
                        ),
                      );
                    }
                    return Positioned(
                      key: labels ? ValueKey(('label', a.id)) : ValueKey(a.id),
                      left: p.dx - r * 1.26,
                      top: p.dy - r,
                      width: r * 2.52,
                      height: 2 * r,
                      child: item,
                    );
                  }

                  return ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _PaintedField(look.base, image, prefs.tint),
                              if (look.teams.isNotEmpty)
                                CustomPaint(
                                  painter: _FlankWash.forSides(
                                    sides,
                                    positions,
                                    formation.field,
                                  ),
                                ),
                              // Keep the art and team colours. A uniform veil
                              // avoids a full-field shader on every frame.
                              if (light &&
                                  !editing &&
                                  look.empty &&
                                  image != null)
                                ColoredBox(color: alpha(_night, .265))
                              else
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      radius: .85,
                                      colors: [
                                        alpha(_night, .02),
                                        alpha(_night, .52),
                                      ],
                                    ),
                                  ),
                                ),
                              if (hasThird)
                                CustomPaint(
                                  painter: _FormationLines(formation.corners, [
                                    for (final t in sides.take(3))
                                      t.first.color,
                                  ]),
                                ),
                              Positioned.fromRect(
                                rect: Rect.fromCenter(
                                  center: middle,
                                  width: dial,
                                  height: dial,
                                ),
                                child: CustomPaint(
                                  painter: _Compass(alpha(_pale, .23)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (strip > 0)
                          for (final (i, group) in sides.indexed)
                            _banner(
                              group.first,
                              Rect.fromLTWH(i * w * .5, head, w * .5, strip),
                              widget.viewerTeam == group.first.team,
                              phone,
                              editing
                                  ? _selectTeam
                                  : (widget.demo ? null : _openEditor),
                            ),
                        for (final (i, rect) in formation.headers.indexed)
                          _banner(
                            sides[i].first,
                            rect,
                            widget.viewerTeam == sides[i].first.team,
                            phone,
                            editing
                                ? _selectTeam
                                : (widget.demo ? null : _openEditor),
                          ),
                        for (final a in actors.values) actorToken(a),
                        if (_shots.isNotEmpty || _embers.isNotEmpty)
                          Positioned.fill(
                            key: ValueKey(('flight', prefs.flame)),
                            child: FlightLayer(
                              flame: prefs.flame,
                              data: FlightBatch([
                                for (final e in _embers.values)
                                  if (!playing.containsKey(e.beat.id))
                                    FlightPainter(
                                      e.clock,
                                      e.beat,
                                      ImpactGeometry(
                                        positions[e.beat.from]!,
                                        positions[e.beat.to]!,
                                        radii[e.beat.to]!,
                                        sourceRadius: radii[e.beat.from]!,
                                      ),
                                      _embers.length > 3
                                          ? Detail.light
                                          : prefs.detail,
                                      actors[e.beat.from]!.color,
                                      speed: e.speed,
                                      pose: pose,
                                      pendingEmbers: true,
                                    ),
                                for (final s in _shots)
                                  FlightPainter(
                                    s.clock,
                                    s.beat,
                                    geometry[s]!,
                                    _shots.length > 6
                                        ? Detail.light
                                        : _shots.length > 3 &&
                                              prefs.detail == Detail.full
                                        ? Detail.balanced
                                        : prefs.detail,
                                    actors[s.beat.from]!.color,
                                    start: s.start,
                                    speed: s.speed,
                                    pose: pose,
                                    showLaunch: sources[s.beat.from] == s,
                                    finishingCut:
                                        _falls[s.beat.to]?.event?.id ==
                                            s.beat.id &&
                                        _falls[s.beat.to]?.kind ==
                                            FinishKind.cut,
                                  ),
                              ]),
                            ),
                          ),
                        for (final a in actors.values)
                          actorToken(a, labels: true),
                        if (group != null)
                          for (final b in group.recipients.values)
                            if (radii[b.to]! >= 15 &&
                                actors[b.to]!.dead == false)
                              Positioned(
                                left: positions[b.to]!.dx - radii[b.to]! * 1.32,
                                top: positions[b.to]!.dy - radii[b.to]! * 1.05,
                                width: radii[b.to]! * 2.64,
                                height: max(18.0, radii[b.to]! * .53),
                                child: _OutcomeMark(
                                  b,
                                  radii[b.to]!,
                                  playing[b.id],
                                ),
                              ),
                        if (shot != null)
                          Positioned(
                            top: head,
                            bottom: foot,
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: shot.clock,
                                builder: (_, _) {
                                  final b = shot.beat;
                                  if (shot.ms < b.lead) {
                                    return _Manifest(
                                      actors[b.from]!,
                                      b,
                                      shot.ms / b.lead,
                                    );
                                  }
                                  final t = shot.ms - b.impact;
                                  if (group != null || t < 0 || b.pending) {
                                    return const SizedBox.shrink();
                                  }
                                  final i = (t / 440).floor();
                                  final ward = i < b.wards.length
                                      ? b.wards[i]
                                      : null;
                                  final color = ward != null
                                      ? (ward.purple ? purple : cyan)
                                      : b.hp > 0
                                      ? coral
                                      : b.kind == Strike.heal
                                      ? healingGreen
                                      : gold;
                                  final outcome = ward != null
                                      ? (ward.purple ? 'SCUDO OCULUM' : 'SCUDO')
                                      : b.contact == Contact.dodge
                                      ? 'RIFLESSI'
                                      : b.wards.isNotEmpty && b.hp == 0
                                      ? 'ASSORBITO'
                                      : b.kind == Strike.heal
                                      ? 'CURA'
                                      : b.critical
                                      ? 'CRITICO'
                                      : b.contact.title.toUpperCase();
                                  final value = ward != null
                                      ? '−${ward.amount}${ward.broken && t - i * 440 > 200 ? " !" : ""}'
                                      : b.hp > 0
                                      ? '−${b.hp} PV'
                                      : b.healed > 0
                                      ? '+${b.healed} PV'
                                      : b.wards.isNotEmpty
                                      ? 'PV intatti'
                                      : b.contact == Contact.effect
                                      ? b.kind.title
                                      : b.contact == Contact.dodge
                                      ? 'Schivata'
                                      : actors[b.to]!.name;
                                  return Align(
                                    alignment: Alignment(0, hasThird ? .05 : 0),
                                    child: Transform.scale(
                                      scale: 1 + .08 * sin(pi * unit(t / 250)),
                                      child: Opacity(
                                        opacity: unit(
                                          (b.length - shot.ms) / 180,
                                        ),
                                        child: Container(
                                          width: w * (phone ? .332 : .185),
                                          height: min(
                                            field * (hasThird ? .18 : .24),
                                            phone ? 88 : 112,
                                          ),
                                          decoration: BoxDecoration(
                                            color: alpha(_night, .95),
                                            border: Border.all(color: color),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 6,
                                            horizontal: 9,
                                          ),
                                          child: Column(
                                            children: [
                                              Expanded(
                                                flex: 2,
                                                child: _text(
                                                  outcome,
                                                  phone ? 13 : 16,
                                                  color,
                                                  false,
                                                  1,
                                                ),
                                              ),
                                              Expanded(
                                                flex: 4,
                                                child: _text(
                                                  value,
                                                  phone ? 24 : 36,
                                                ),
                                              ),
                                              if (!tiny)
                                                Expanded(
                                                  flex: 2,
                                                  child: _text(
                                                    ward != null &&
                                                            ward.broken &&
                                                            t - i * 440 > 200
                                                        ? 'IN FRANTUMI'
                                                        : actors[b.to]!.name
                                                              .toUpperCase(),
                                                    phone ? 11 : 14,
                                                    color,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        if (!clean)
                          Positioned(
                            top: 0,
                            height: head,
                            left: 0,
                            right: 0,
                            child: ColoredBox(
                              color: glass,
                              child: Row(
                                children: [
                                  if (!phone)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            _text(
                                              'OCULUM   /   ${widget.demo ? "PROVA FIGHT" : "FIGHT"}',
                                              12,
                                              gold,
                                              false,
                                              1.5,
                                            ),
                                            _text(
                                              widget.title,
                                              22,
                                              ivory,
                                              true,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    flex: phone ? 1 : 2,
                                    child: Column(
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: _text(
                                            '${phone ? "${widget.title.toUpperCase()}    /    " : ""}ROUND  ${widget.round.toString().padLeft(2, "0")}',
                                            phone ? 12 : 15,
                                            gold,
                                            false,
                                            2,
                                          ),
                                        ),
                                        Expanded(
                                          flex: 5,
                                          child: AnimatedSwitcher(
                                            duration: Duration(
                                              milliseconds:
                                                  motion &&
                                                      prefs.motion &&
                                                      widget.graphics?.value !=
                                                          false
                                                  ? 235
                                                  : 0,
                                            ),
                                            transitionBuilder: (child, anim) =>
                                                SlideTransition(
                                                  position: Tween(
                                                    begin: const Offset(.09, 0),
                                                    end: Offset.zero,
                                                  ).animate(anim),
                                                  child: FadeTransition(
                                                    opacity: anim,
                                                    child: child,
                                                  ),
                                                ),
                                            child: Row(
                                              key: ValueKey(widget.active),
                                              children: [
                                                for (final (a, label) in [
                                                  (near(-1), 'PRIMA'),
                                                  (active, 'IN TURNO'),
                                                  (near(1), 'DOPO'),
                                                ])
                                                  Expanded(
                                                    flex: a == active ? 4 : 3,
                                                    child: InkWell(
                                                      onTap: a == null
                                                          ? null
                                                          : () => _choose(a),
                                                      child: Container(
                                                        decoration: BoxDecoration(
                                                          border: Border(
                                                            bottom: BorderSide(
                                                              color:
                                                                  a?.color ??
                                                                  gold,
                                                              width: a == active
                                                                  ? 3
                                                                  : 1,
                                                            ),
                                                          ),
                                                          gradient: LinearGradient(
                                                            begin: Alignment
                                                                .topCenter,
                                                            end: Alignment
                                                                .bottomCenter,
                                                            colors: [
                                                              Colors
                                                                  .transparent,
                                                              alpha(
                                                                a?.color ??
                                                                    gold,
                                                                a == active
                                                                    ? 0.22
                                                                    : .04,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 4,
                                                            ),
                                                        child: Column(
                                                          children: [
                                                            Expanded(
                                                              flex: 2,
                                                              child: _text(
                                                                label,
                                                                phone ? 10 : 12,
                                                                a == active
                                                                    ? gold
                                                                    : _pale,
                                                                false,
                                                                1.4,
                                                              ),
                                                            ),
                                                            Expanded(
                                                              flex: 4,
                                                              child: _text(
                                                                a?.name ?? '—',
                                                                a == active
                                                                    ? phone
                                                                          ? 18
                                                                          : 24
                                                                    : phone
                                                                    ? 14
                                                                    : 18,
                                                                a?.color ??
                                                                    ivory,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!phone &&
                                      !editing &&
                                      widget.previewSettings == null)
                                    IconButton(
                                      tooltip: 'Colori del Fight',
                                      onPressed: _openEditor,
                                      icon: const Icon(
                                        Icons.palette_outlined,
                                        color: gold,
                                      ),
                                    ),
                                  if (!phone)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        child: Wrap(
                                          alignment: WrapAlignment.end,
                                          spacing: 10,
                                          runSpacing: 4,
                                          children: [
                                            for (final t in sides.take(4))
                                              _text(
                                                t.first.teamName.toUpperCase(),
                                                13,
                                                t.first.color,
                                                false,
                                                1,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (!editing || widget.rollLink != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: foot,
                            child: Container(
                              decoration: BoxDecoration(
                                color: alpha(_night, .965),
                                border: Border(
                                  top: BorderSide(color: tint, width: 2),
                                ),
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: phone ? 10 : 20,
                                vertical: tiny ? 1 : 4,
                              ),
                              child: Row(
                                children: [
                                  if (group != null)
                                    Expanded(
                                      child: _GroupButton(
                                        group,
                                        actors[group.items.first.from]!,
                                        () => setState(
                                          () => _panel = (
                                            group.items.first.from,
                                            group.items.first.groupId,
                                          ),
                                        ),
                                        phone,
                                      ),
                                    )
                                  else
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 2,
                                            child: _text(
                                              last == null
                                                  ? (widget.demo
                                                        ? 'PROVA FIGHT    /    EIVA'
                                                        : 'FIGHT')
                                                  : '${actors[last.from]!.name.toUpperCase()}   /   ${actors[last.to]!.name.toUpperCase()}',
                                              phone ? 14 : 16,
                                              last == null
                                                  ? tint
                                                  : actors[last.from]!.color,
                                              false,
                                              1.4,
                                            ),
                                          ),
                                          Expanded(
                                            flex: 3,
                                            child: _text(
                                              last?.title ??
                                                  'Scegli una pedina',
                                              phone ? 23 : 28,
                                              last?.kind == Strike.heal
                                                  ? healingGreen
                                                  : ivory,
                                              true,
                                            ),
                                          ),
                                          Expanded(
                                            flex: phone ? 4 : 2,
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Semantics(
                                                key: const ValueKey(
                                                  'eiva_result',
                                                ),
                                                liveRegion: true,
                                                child: AnimatedBuilder(
                                                  animation:
                                                      shot?.clock ??
                                                      kAlwaysCompleteAnimation,
                                                  builder: (_, _) => Text(
                                                    shot != null &&
                                                            shot.ms <
                                                                shot.beat.impact
                                                        ? shot.beat.kind.title
                                                        : (last?.result ??
                                                              (widget.previewSettings ==
                                                                      null
                                                                  ? 'Apri le azioni o consulta la scheda'
                                                                  : widget
                                                                        .openEditor
                                                                  ? 'Tocca per simulare un colpo su tre bersagli'
                                                                  : 'Tocca una pedina per provare il raggio')),
                                                    style: TextStyle(
                                                      color:
                                                          last?.kind ==
                                                              Strike.heal
                                                          ? healingGreen
                                                          : last
                                                                    ?.wards
                                                                    .lastOrNull
                                                                    ?.purple ==
                                                                true
                                                          ? purple
                                                          : last
                                                                    ?.wards
                                                                    .isNotEmpty ==
                                                                true
                                                          ? cyan
                                                          : gold,
                                                      fontFamily: "Roboto",
                                                      fontSize: phone
                                                          ? 12.5
                                                          : 17,
                                                      height: 1.12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    maxLines: phone ? 3 : 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (widget.rollLink != null)
                                    // The live sheet die replaces the recorded pair only
                                    // until dismissal. Its overlay follows this exact
                                    // transform during rotation and safe-area changes.
                                    SizedBox(
                                      key: const ValueKey('eiva_roll_slot'),
                                      width: min(132.0, w * .305),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: CompositedTransformTarget(
                                          link: widget.rollLink!,
                                          child: const SizedBox.square(
                                            dimension: 166,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (last != null)
                                    for (final attack
                                        in (group == null
                                            ? const [true, false]
                                            : group.commonRoll
                                            ? const [true]
                                            : const <bool>[]))
                                      if ((attack
                                              ? last.attack
                                              : last.defense) !=
                                          null)
                                        SizedBox(
                                          width: phone ? 63 : 104,
                                          child: _Die(
                                            attack ? 'ATTACCO' : 'DIFESA',
                                            (attack
                                                ? last.attack
                                                : last.defense)!,
                                            attack
                                                ? last.natural
                                                : last.defenseRoll,
                                            actors[attack
                                                    ? last.from
                                                    : last.to]!
                                                .color,
                                          ),
                                        ),
                                  if (!phone) const SizedBox(width: 12),
                                  if (!widget.demo &&
                                      !editing &&
                                      widget.previewSettings != null)
                                    IconButton(
                                      tooltip: 'Colori del Fight',
                                      onPressed: _openEditor,
                                      icon: const Icon(
                                        Icons.palette_outlined,
                                        color: gold,
                                      ),
                                    ),
                                  if (!editing &&
                                      widget.previewSettings == null)
                                    Flex(
                                      direction: foot < 108
                                          ? Axis.horizontal
                                          : Axis.vertical,
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        for (final item in <Widget>[
                                          if (hasEffects)
                                            IconButton(
                                              tooltip: 'Salta effetti',
                                              onPressed: () => setState(_clear),
                                              icon: const Icon(
                                                Icons.skip_next,
                                                color: gold,
                                              ),
                                            ),
                                          if (!hasEffects &&
                                              widget.setBackdrop != null)
                                            IconButton(
                                              tooltip: 'Sfondo del Master',
                                              onPressed: widget.setBackdrop,
                                              icon: const Icon(
                                                Icons.landscape,
                                                color: gold,
                                              ),
                                            ),
                                          if (phone &&
                                              ((!hasEffects &&
                                                      widget.setBackdrop ==
                                                          null) ||
                                                  foot >= 135))
                                            IconButton(
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 44,
                                                    height: 40,
                                                  ),
                                              tooltip: 'Colori del Fight',
                                              onPressed: _openEditor,
                                              icon: const Icon(
                                                Icons.palette_outlined,
                                                color: gold,
                                              ),
                                            ),
                                          IconButton(
                                            tooltip: 'Grafica e suoni',
                                            onPressed: () => showFightSettings(
                                              context,
                                              panels: _settingsPanels,
                                              editInk: _openEditor,
                                              scope: widget.inkScope,
                                              readInkScope: () =>
                                                  mounted &&
                                                      widget.viewIsCurrent
                                                              ?.call() !=
                                                          false
                                                  ? widget.inkScope
                                                  : null,
                                            ),
                                            icon: const Icon(
                                              Icons.tune,
                                              color: _pale,
                                            ),
                                          ),
                                        ])
                                          SizedBox(
                                            width: 44,
                                            height: min(
                                              42.0,
                                              max(0.0, foot - 10),
                                            ),
                                            child: item,
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                        if (group != null &&
                            _panel ==
                                (
                                  group.items.first.from,
                                  group.items.first.groupId,
                                ))
                          Positioned.fill(
                            child: _GroupPanel(
                              group,
                              actors,
                              () => setState(() => _panel = null),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if ((!editing || widget.reactionDue) && widget.actions != null)
              widget.actions!,
          ],
        ),
      ),
    );
    return PopScope(
      canPop: !editing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && editing) _closeEditor();
      },
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 805 ||
                (box.maxWidth >= 565 && box.maxHeight < 485);
            final compact = box.maxHeight < 625;
            final panel = wide
                ? min(406.0, max(308.0, box.maxWidth * .328))
                : min(box.maxHeight * (compact ? .64 : .577), 595.0);
            return Flex(
              direction: wide ? Axis.horizontal : Axis.vertical,
              children: [
                Expanded(child: board),
                if (editing)
                  SizedBox(
                    width: wide ? panel : box.maxWidth,
                    height: wide ? box.maxHeight : panel,
                    child: Theme(
                      data: _editorStyle,
                      child: _FieldEditor(
                        value: personal,
                        comparing: _original,
                        compare: (show) => setState(() => _original = show),
                        selected: _selected,
                        onSelect: (id) => setState(() => _selected = id),
                        teams: [
                          for (final side in sides)
                            widget.actors.firstWhere(
                              (a) => a.team == side.first.team,
                            ),
                        ],
                        own: widget.viewerTeam,
                        teamKey: _teamKey,
                        mode: prefs.field,
                        tint: prefs.tint,
                        hasMaster: widget.backdrop != null,
                        hasMonster: widget.monster != null,
                        change: (next) => setState(() {
                          _draft = next;
                          _original = false;
                        }),
                        save: () => _closeEditor(save: true),
                        cancel: () => _closeEditor(),
                        horizontal: wide,
                        sample: widget.previewSettings != null,
                        temporary: prefs.temporary,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Die extends StatelessWidget {
  const _Die(this.label, this.total, this.natural, this.tint);
  final String label;
  final int total;
  final int? natural;
  final Color tint;
  @override
  Widget build(BuildContext context) {
    final plus = natural == null ? 0 : total - natural!;
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 96,
        height: 108,
        child: Column(
          children: [
            _text(label, 13, tint, false, 1),
            Expanded(
              child: AspectRatio(
                aspectRatio: 1.14,
                child: ClipPath(
                  clipper: const _Seal(6),
                  child: ColoredBox(
                    color: tint,
                    child: Padding(
                      padding: const EdgeInsets.all(2.2),
                      child: ClipPath(
                        clipper: const _Seal(6),
                        child: ColoredBox(
                          color: _night,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            child: _text('$total', 33, tint),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _text(
              natural == null || natural == 0
                  ? ''
                  : '$natural ${plus < 0 ? "−" : "+"} ${plus.abs()}',
              15,
            ),
          ],
        ),
      ),
    );
  }
}
