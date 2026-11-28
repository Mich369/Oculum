import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';
import '../services/oculum_lite_saves.dart';

typedef LiteUnlockNotice = ({String name, String detail});

List<LiteUnlockNotice> liteNewUnlocks(
  OculumLiteProgress previous,
  OculumLiteProgress current,
  String Function(LiteHero) heroName,
) {
  final milestones = liteMilestoneRewards
      .where((reward) => current.unlocked(reward) && !previous.unlocked(reward))
      .toList();
  final shownHeroes = milestones.map((reward) => reward.hero).toSet();
  return [
    for (final reward in milestones)
      (
        name: reward.weapon?.label ?? heroName(reward.hero!),
        detail: '${reward.difficulty.label} · ${reward.floors} piani',
      ),
    for (final hero in LiteHero.values)
      if (!shownHeroes.contains(hero) &&
          current.canPlay(hero) &&
          !previous.canPlay(hero))
        (name: heroName(hero), detail: 'Personaggio'),
    for (final pet in current.discoveredPets.difference(
      previous.discoveredPets,
    ))
      (name: pet.label, detail: 'Compagno'),
  ];
}

void showLiteUnlocks(BuildContext context, List<LiteUnlockNotice> unlocked) {
  if (unlocked.isEmpty) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
      backgroundColor: const Color(0xff17121b),
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Color(0xff9d704d)),
        borderRadius: BorderRadius.all(Radius.circular(7)),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            unlocked.length == 1
                ? 'Sbloccato'
                : '${unlocked.length} premi sbloccati',
            style: const TextStyle(
              color: Color(0xffd9a766),
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final entry in unlocked.take(3))
            OculumLiteRewardTile(
              name: entry.name,
              detail: entry.detail,
              unlocked: true,
            ),
        ],
      ),
    ),
  );
}

class OculumLiteRewardTile extends StatelessWidget {
  const OculumLiteRewardTile({
    super.key,
    required this.name,
    required this.detail,
    required this.unlocked,
  });

  final String name, detail;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final gold = unlocked ? const Color(0xffe0ad73) : const Color(0xff8d7980);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Semantics(
        label: unlocked ? 'Sbloccato' : 'Da sbloccare',
        child: CustomPaint(
          size: const Size(35, 35),
          painter: _OculumRewardSeal(gold, unlocked),
        ),
      ),
      title: Text(
        name,
        style: TextStyle(color: gold, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(detail, style: const TextStyle(color: Color(0xffd0bec3))),
    );
  }
}

class _OculumRewardSeal extends CustomPainter {
  const _OculumRewardSeal(this.ink, this.unlocked);

  final Color ink;
  final bool unlocked;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = size.width / 36;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(unit);
    final shape = Path()
      ..moveTo(0, -16)
      ..lineTo(15, -8)
      ..lineTo(15, 8)
      ..lineTo(0, 16)
      ..lineTo(-15, 8)
      ..lineTo(-15, -8)
      ..close();
    canvas.drawPath(shape, Paint()..color = const Color(0xff2d1921));
    final border = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawPath(shape, border);
    final eye = Path()
      ..moveTo(-10, 0)
      ..quadraticBezierTo(0, -10, 10, 0)
      ..quadraticBezierTo(0, 10, -10, 0);
    canvas.drawPath(eye, border);
    canvas.drawCircle(
      Offset.zero,
      2.9,
      unlocked ? (Paint()..color = ink) : border,
    );
    for (final y in [-11.0, 11.0]) {
      canvas.drawLine(Offset(-1.3, y), Offset(1.3, y), border);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OculumRewardSeal old) =>
      old.ink != ink || old.unlocked != unlocked;
}
