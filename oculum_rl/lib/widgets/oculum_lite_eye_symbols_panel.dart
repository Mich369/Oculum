import 'package:flutter/material.dart';

import '../game/oculum_lite_run.dart';
import 'oculum_lite_arena.dart';

typedef LiteEyeSymbolsPanelState = ({
  LiteRun run,
  LiteCoopFighter? fighter,
  bool canAct,
});

Future<void> showLiteEyeSymbolsPanel(
  BuildContext context, {
  required LiteEyeSymbolsPanelState? Function() read,
  required ValueChanged<LiteEyeRelicUpgrade> buy,
  Listenable? refresh,
}) => showDialog<void>(
  context: context,
  builder: (context) => StatefulBuilder(
    builder: (context, update) {
      Widget dialog(BuildContext context, Widget? child) {
        final state = read();
        return AlertDialog(
          scrollable: true,
          title: const Text('Simboli degli Occhi'),
          content: SizedBox(
            width: 420,
            child: state == null
                ? const Text('Partita in attesa di sincronizzazione.')
                : _offers(state, (upgrade) => update(() => buy(upgrade))),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Chiudi'),
            ),
          ],
        );
      }

      return refresh == null
          ? dialog(context, null)
          : AnimatedBuilder(animation: refresh, builder: dialog);
    },
  ),
);

Widget _offers(
  LiteEyeSymbolsPanelState state,
  ValueChanged<LiteEyeRelicUpgrade> buy,
) {
  final (run: run, fighter: fighter, canAct: canAct) = state;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [
        const Image(image: OculumLiteArena.eyeSymbolsArt, width: 35, height: 35,
            excludeFromSemantics: true),
        const SizedBox(width: 8),
        Text('Disponibili · ${run.eyeSymbolsOf(fighter)}'),
      ]),
      if (run.hasSecretRelic(LiteSecretRelic.pocketWatch, fighter))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Image(
            image: OculumLiteArena.secretRelicArts[LiteSecretRelic.pocketWatch]!,
            width: 44,
            height: 44,
            excludeFromSemantics: true,
          ),
          title: Text(LiteSecretRelic.pocketWatch.label),
        ),
      for (final upgrade in LiteEyeRelicUpgrade.values)
        _EyeRelicOffer(
          upgrade: upgrade,
          bought: run.eyeRelicUpgraded(upgrade, fighter),
          owned: run.hasSecretRelic(upgrade.relic, fighter),
          onBuy: canAct && run.canBuyEyeRelicUpgrade(upgrade, fighter)
              ? () => buy(upgrade)
              : null,
        ),
    ],
  );
}

class _EyeRelicOffer extends StatelessWidget {
  const _EyeRelicOffer({
    required this.upgrade,
    required this.bought,
    required this.owned,
    required this.onBuy,
  });

  final LiteEyeRelicUpgrade upgrade;
  final bool bought;
  final bool owned;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final cost = upgrade.cost == 1 ? '1 simbolo' : '${upgrade.cost} simboli';
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Image(
              image: OculumLiteArena.secretRelicArts[upgrade.relic]!,
              width: 44,
              height: 44,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(upgrade.relic.label,
                style: Theme.of(context).textTheme.titleSmall)),
          ]),
          Text('Attuale · ${upgrade.effectLabel(upgraded: bought)}'),
          if (!bought) Text('Dopo · ${upgrade.effectLabel(upgraded: true)}'),
          if (!owned) const Text('Reliquia da trovare'),
          if (bought)
            const Text('Potenziato')
          else
            FilledButton.tonal(
              key: ValueKey('eye-upgrade-${upgrade.name}'),
              onPressed: onBuy,
              child: Text('Potenzia · $cost'),
            ),
        ],
      ),
    );
  }
}
