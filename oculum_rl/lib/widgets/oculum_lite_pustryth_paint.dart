part of 'oculum_lite_arena.dart';

const _putridChalk = Color(0xffd7d5a2);
const _putridShade = Color(0xff302619);
const _putridMoss = Color(0xff8c914c);

void _paintPustryth(
  Canvas canvas,
  ui.Image atlas,
  LiteStride? stride,
  double lead, {
  required bool fallen,
  required double fallProgress,
  required bool dashing,
  required double windup,
  required double release,
  double hurt = 0,
}) {
  const walk = [1, 0, 2, 0];
  const run = [3, 2, 5, 1];
  final speed = stride?.speed ?? 0;
  final running =
      speed > LiteEnemyKind.pustryth.speed * .87 && stride?.walking != true;
  final travel = (stride?.distance ?? 0) + speed * lead;
  final step = (travel * (running ? 3.45 : 2.4)).floor() % 4;
  final frame = switch (speed) {
    _ when fallen => fallProgress < .42 ? 6 : 7,
    _ when release > lead => release > .12 ? 10 : 11,
    _ when windup > .34 => 8,
    _ when windup > .18 => 9,
    _ when windup > 0 => 4,
    _ when dashing => 5,
    _ when hurt > lead => 6,
    _ when speed < .075 => 0,
    _ => (running ? run : walk)[step],
  };

  const cell = 256.0;
  const size = 3.0;
  final source = Rect.fromLTWH(
    (frame % 4) * cell,
    (frame ~/ 4) * cell,
    cell,
    cell,
  );
  const destination = Rect.fromLTWH(-size / 2, -size * 236 / cell, size, size);
  canvas.drawImageRect(atlas, source, destination, _monsterSampler);
}

void _paintPustrythWindup(Canvas canvas, LiteRun run, LiteEnemy enemy) {
  final start = _offset(enemy.position);
  final phase = (1 - enemy.windup / litePustrythWindup).clamp(0.0, 1.0);
  for (final lane in run.pustrythWarningEnds(enemy)) {
    final end = _offset(lane);
    final delta = end - start;
    if (delta.distance <= .1) continue;
    final ahead = delta / delta.distance;
    final side = Offset(-ahead.dy, ahead.dx) * liteMiasmaLaneWidth;
    _poly(
      canvas,
      [start - side, start + side, end + side, end - side],
      _putridMoss.withValues(alpha: .11 + phase * .14),
      stroke: _putridChalk.withValues(alpha: .35 + phase * .47),
      width: .041,
    );
    _lines(
      canvas,
      [start, start + delta * phase],
      _putridChalk.withValues(alpha: .46 + phase * .30),
      .066,
    );
    for (var step = 1; step < 5; step++) {
      final point = start + delta * (step / 5);
      _lines(
        canvas,
        [point - side, point + ahead * .13, point + side],
        _putridMoss.withValues(alpha: .65),
        .033,
      );
    }
  }
}

void _paintMiasmaCast(Canvas canvas, Offset at, Offset delta, double phase) {
  final length = delta.distance;
  if (length <= .1) return;
  final tangent = delta / length;
  final normal = Offset(-tangent.dy, tangent.dx);
  final tip = at + delta * (.50 + .50 * math.min(1, phase * 4));
  final fade = 1 - phase;
  for (var strand = -2; strand <= 2; strand++) {
    final stretch = strand * .10;
    final thread = [
      at + normal * stretch * .35,
      Offset.lerp(at, tip, .25)! + normal * (stretch + .06),
      Offset.lerp(at, tip, .49)! + normal * (stretch * 1.6 - .07),
      Offset.lerp(at, tip, .73)! + normal * stretch * 1.9,
      tip + normal * stretch,
    ];
    _lines(canvas, thread, _putridShade.withValues(alpha: fade * .77), .082);
    _lines(canvas, thread, _putridChalk.withValues(alpha: fade * .79), .035);
  }
}

void _paintMiasmaGround(Canvas canvas, Offset at, double alpha) {
  final span = [
    for (var corner = 0; corner < 8; corner++)
      Offset.fromDirection(math.pi * corner / 4, corner.isEven ? 1.38 : 1.29),
  ];
  _poly(
    canvas,
    [for (final edge in span) at + edge],
    _putridMoss.withValues(alpha: alpha * .20),
    stroke: _putridShade.withValues(alpha: alpha * .83),
    width: .058,
  );
  for (final edge in span) {
    _lines(
      canvas,
      [at, at + edge],
      _putridChalk.withValues(alpha: alpha * .31),
      .044,
    );
  }
  for (final diameter in [.31, .63, .94]) {
    _lines(
      canvas,
      [
        for (final edge in span) at + edge * diameter,
        at + span.first * diameter,
      ],
      _putridChalk.withValues(alpha: alpha * .60),
      .052,
    );
  }
}
