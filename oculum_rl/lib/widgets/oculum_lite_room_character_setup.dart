import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';
import 'oculum_lite_arena.dart';

/// Keeps the online room's character and equipment controls next to the
/// gameplay figure on wide screens, and the figure below the hero on phones.
class OculumLiteRoomCharacterSetup extends StatelessWidget {
  const OculumLiteRoomCharacterSetup({
    super.key,
    required this.hero,
    required this.weapon,
    required this.appearance,
    required this.selection,
    required this.options,
    this.showPreview = true,
  });

  final LiteHero hero;
  final LiteWeapon weapon;
  final OculumLiteAppearance appearance;
  final Widget selection;
  final List<Widget> options;
  final bool showPreview;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = showPreview && constraints.maxWidth >= 520;
      // The Duplicatore's smaller pose has room to grow. Other heroes keep
      // the gameplay painter's scale so tall bodies and large weapons fit.
      final compactFigure = hero == LiteHero.duplicatore;
      final figureScale = compactFigure ? (wide ? 1.28 : 1.40) : 1.0;
      final figureOffset = compactFigure
          ? Offset(0, wide ? -25 : -28)
          : Offset.zero;
      final preview = showPreview
          ? Semantics(
              image: true,
              label: 'Anteprima a figura intera',
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xff856345)),
                  borderRadius: BorderRadius.circular(14),
                  gradient: const RadialGradient(
                    center: Alignment(0, -.24),
                    radius: .93,
                    colors: [
                      Color(0xff562835),
                      Color(0xff271d28),
                      Color(0xff151319),
                    ],
                  ),
                ),
                child: SizedBox(
                  height: wide ? 236 : 208,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Transform.translate(
                      offset: figureOffset,
                      child: Transform.scale(
                        scale: figureScale,
                        child: OculumLiteHeroPreview(
                          hero: hero,
                          weapon: weapon,
                          appearance: appearance,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null;
      final fields = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          selection,
          if (preview != null && !wide) ...[
            const SizedBox(height: 10),
            preview,
            const SizedBox(height: 10),
          ],
          ...options,
        ],
      );
      if (!wide || preview == null) return fields;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: fields),
          const SizedBox(width: 16),
          SizedBox(width: 224, child: preview),
        ],
      );
    },
  );
}
